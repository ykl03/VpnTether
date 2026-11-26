#!/usr/bin/env python3
"""Verify Java-generated IPv6 guard in a disposable network namespace only."""
import json
import os
import pathlib
import shlex
import signal
import subprocess as sp
import sys
from forwarding_lab import ip, run, namespace, link

RECEIVE = r'''
import socket,sys,time
kind,addr=sys.argv[1:]
s=socket.socket(socket.AF_INET6, socket.SOCK_RAW if kind=='ra' else socket.SOCK_DGRAM,
                socket.IPPROTO_ICMPV6 if kind=='ra' else 0)
s.bind((addr,0 if kind=='ra' else 546)); s.settimeout(.6)
print('ready',flush=True)
end=time.monotonic()+.6
try:
    while time.monotonic()<end:
        p,_=s.recvfrom(2048)
        if (kind=='ra' and p and p[0]==134) or (kind=='dhcp6' and p==b'lab-dhcpv6-reply'):
            print('received',flush=True);sys.exit(0)
except socket.timeout: pass
print('blocked',flush=True)
'''
SEND = r'''
import socket,sys,struct
kind,source,dest,iface=sys.argv[1:]
s=socket.socket(socket.AF_INET6, socket.SOCK_RAW if kind=='ra' else socket.SOCK_DGRAM,
                socket.IPPROTO_ICMPV6 if kind=='ra' else 0)
s.setsockopt(socket.SOL_SOCKET,socket.SO_BINDTODEVICE,iface.encode()+b'\0')
s.bind((source,0 if kind=='ra' else 547))
if kind=='ra':
    s.setsockopt(socket.IPPROTO_IPV6,socket.IPV6_UNICAST_HOPS,255)
    payload=struct.pack('!BBHBBHII',134,0,0,64,0,1800,0,0)
else: payload=b'lab-dhcpv6-reply'
try: s.sendto(payload,(dest,0 if kind=='ra' else 546))
except OSError: pass
'''


def main():
    if os.geteuid()!=0 or os.readlink('/proc/self/ns/net')==os.readlink('/proc/1/ns/net'):
        raise SystemExit('Fresh root network namespace required')
    if [n['ifname'] for n in json.loads(ip('-j','link','show'))] != ['lo']:
        raise SystemExit('Refusing to run on existing network')
    children=[]
    try:
        ap=namespace(children); uplink=namespace(children)
        ip('link','set','lo','up')
        for router,peer,ns,v4a,v4b,v6a,v6b in (
            ('ap_test','client',ap,'192.0.2.1/24','192.0.2.2/24','fd00:1::1','fd00:1::2'),
            ('uplink_test','outside',uplink,'198.51.100.1/24','198.51.100.2/24','fd00:2::1','fd00:2::2'),
        ):
            link(router,peer,ns,v4a,v4b)
            ip('-6','addr','add',v6a+'/64','dev',router,'nodad')
            ip('-6','addr','add',v6b+'/64','dev',peer,'nodad',ns=ns)
            mac=json.loads(ip('-j','link','show','dev',router))[0]['address']
            pmac=json.loads(ip('-j','link','show','dev',peer,ns=ns))[0]['address']
            ip('-6','neigh','replace',v6b,'lladdr',pmac,'nud','permanent','dev',router)
            ip('-6','neigh','replace',v6a,'lladdr',mac,'nud','permanent','dev',peer,ns=ns)
        fw='ip6tables-legacy' if '--legacy' in sys.argv else 'ip6tables'
        def probe(kind,ns,iface,source,dest,want):
            p=sp.Popen(['nsenter','-t',str(ns),'-n','--',sys.executable,'-u','-c',RECEIVE,kind,dest],
                       stdout=sp.PIPE,text=True)
            children.append(p)
            if p.stdout.readline().strip()!='ready': raise AssertionError('listener failed')
            run(sys.executable,'-c',SEND,kind,source,dest,iface)
            out,_=p.communicate(timeout=3)
            if p.returncode or out.strip()!=want: raise AssertionError(f'{kind} {iface}: {out!r}, expected {want}')
            print(f'PASS {kind} on {iface}: {want}',flush=True)
        for kind in ('ra','dhcp6'):
            probe(kind,ap,'ap_test','fd00:1::1','fd00:1::2','received')
        script=(pathlib.Path(__file__).parent/'ipv4only-test-commands.txt').read_text()
        for operation in ('ADD','CHECK'):
            for row in script.splitlines():
                if row.startswith(operation+' '):
                    cmd=shlex.split(row.split(' ',1)[1]); cmd[0]=fw; run(*cmd)
        for kind in ('ra','dhcp6'):
            probe(kind,ap,'ap_test','fd00:1::1','fd00:1::2','blocked')
            probe(kind,uplink,'uplink_test','fd00:2::1','fd00:2::2','received')
        for row in script.splitlines():
            if row.startswith('DEL '):
                cmd=shlex.split(row[4:]);cmd[0]=fw;run(*cmd)
        for kind in ('ra','dhcp6'):
            probe(kind,ap,'ap_test','fd00:1::1','fd00:1::2','received')
        if 'vpt4:' in run(fw,'-S'): raise AssertionError('guard leaked after rollback')
        print('PASS exact tagged rollback: clean')
    finally:
        for p in reversed(children):
            if p.poll() is None:
                p.send_signal(signal.SIGTERM)
                try: p.wait(timeout=2)
                except sp.TimeoutExpired: p.kill();p.wait()


if __name__=='__main__': main()
