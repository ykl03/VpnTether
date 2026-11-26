#!/usr/bin/env python3
"""Disposable WSL Linux routing experiment. Refuses to run on a networked host.

Launch inside `unshare --net`. All addresses are documentation ranges or ULA;
there is no internet egress. This is not a phone installer or live backend.
"""
import json
import os
import signal
import subprocess as sp
import sys

PYTHON = sys.executable
DEST4 = '203.0.113.20'
DEST6 = 'fd00:20::20'
GATEWAY = '192.0.2.1'
CLIENT = '192.0.2.2'
CLIENT_NET = '192.0.2.0/24'
ROUTE_TABLE = '18390'
AP, TUN, WAN = 'vpt_ap', 'vpt_tun', 'vpt_wan'

HOLD = "import os,signal; print(os.getpid(),flush=True); signal.pause()"
SERVER = r'''
import selectors,socket,sys
s=selectors.DefaultSelector(); role=sys.argv[1]
for address in sys.argv[2:]:
    fam=socket.AF_INET6 if ':' in address else socket.AF_INET
    for kind,port,name in [(socket.SOCK_STREAM,18080,'tcp'),(socket.SOCK_DGRAM,18080,'udp'),(socket.SOCK_STREAM,53,'dns-tcp'),(socket.SOCK_DGRAM,53,'dns-udp')]:
        x=socket.socket(fam,kind); x.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
        if fam==socket.AF_INET6: x.setsockopt(socket.IPPROTO_IPV6,socket.IPV6_V6ONLY,1)
        x.bind((address,port))
        if kind==socket.SOCK_STREAM: x.listen(8)
        s.register(x,selectors.EVENT_READ,(kind,name))
print('ready',flush=True)
while True:
    for key,_ in s.select():
        x=key.fileobj; kind,name=key.data
        if kind==socket.SOCK_STREAM:
            c,_=x.accept()
            with c:
                c.settimeout(.5)
                try:
                    data=c.recv(256)
                    if not data: continue
                    print(name,data.decode('ascii'),flush=True)
                    c.sendall(role.encode('ascii'))
                except OSError: pass
        else:
            data,addr=x.recvfrom(256)
            print(name,data.decode('ascii'),flush=True)
            x.sendto(role.encode('ascii'),addr)
'''
CLIENT_PROBE = r'''
import socket,sys
addr,kind,port,tag=sys.argv[1:]; socktype=socket.SOCK_STREAM if kind=='tcp' else socket.SOCK_DGRAM
with socket.socket(socket.AF_INET6 if ':' in addr else socket.AF_INET,socktype) as s:
    s.settimeout(.35)
    try:
        s.connect((addr,int(port))); s.sendall(tag.encode('ascii')); print(s.recv(64).decode('ascii'))
    except OSError: print('blocked')
'''


def run(*argv, ns=None):
    command = ([] if ns is None else ['nsenter', '-t', str(ns), '-n', '--']) + list(argv)
    return sp.run(command, text=True, capture_output=True, check=True).stdout.strip()


def ip(*argv, ns=None):
    return run('ip', *argv, ns=ns)


def launch(argv, children, expected=None):
    process = sp.Popen(argv, stdout=sp.PIPE, text=True)
    children.append(process)
    value = process.stdout.readline().strip()
    if not value or (expected is not None and value != expected):
        raise RuntimeError(f'unexpected child handshake: {value!r}')
    return process, value


def namespace(children):
    _, value = launch(['unshare', '--net', '--', PYTHON, '-u', '-c', HOLD], children)
    ns = int(value)
    ip('link', 'set', 'lo', 'up', ns=ns)
    return ns


def link(router, peer, ns, router_cidr, peer_cidr):
    ip('link', 'add', router, 'type', 'veth', 'peer', 'name', peer)
    ip('link', 'set', peer, 'netns', str(ns))
    ip('addr', 'add', router_cidr, 'dev', router)
    ip('addr', 'add', peer_cidr, 'dev', peer, ns=ns)
    ip('link', 'set', router, 'up')
    ip('link', 'set', peer, 'up', ns=ns)


def probe(ns, addr, proto, port, tag, expected):
    answer = run(PYTHON, '-c', CLIENT_PROBE, addr, proto, str(port), tag, ns=ns)
    if answer != expected:
        raise AssertionError(f'{tag}: expected {expected}, observed {answer}')
    print(f'PASS {tag}: {answer}', flush=True)


def guards(fw):
    # Terminal rules below the dedicated table lookup and before any normal routing.
    ip('-4', 'rule', 'add', 'priority', '17800', 'iif', AP, 'unreachable')
    ip('-6', 'rule', 'add', 'priority', '17800', 'iif', AP, 'unreachable')
    run(fw, '-N', 'VPT_LAB_FWD')
    run(fw, '-A', 'VPT_LAB_FWD', '-j', 'DROP')
    run(fw, '-I', 'FORWARD', '1', '-i', AP, '-j', 'VPT_LAB_FWD')
    run(fw, '-I', 'FORWARD', '1', '-o', AP, '-j', 'DROP')
    # Deny access to host DNS and proxies through the AP; leave DHCP usable.
    run(fw, '-I', 'INPUT', '1', '-i', AP, '-j', 'DROP')
    run(fw, '-I', 'INPUT', '1', '-i', AP, '-p', 'udp', '--sport', '68', '--dport', '67', '-j', 'ACCEPT')
    fw6 = 'ip6tables-legacy' if fw.endswith('-legacy') else 'ip6tables'
    run(fw6, '-I', 'INPUT', '1', '-i', AP, '-j', 'DROP')
    run(fw6, '-I', 'FORWARD', '1', '-i', AP, '-j', 'DROP')
    run(fw6, '-I', 'FORWARD', '1', '-o', AP, '-j', 'DROP')
    # Guards deliberately installed before route/allow rules. No forwarding yet.


def allow_tunnel(fw):
    # Point-to-point veth models egress interface identity in the lab. Android
    # native TUN has an on-link default instead of this synthetic next hop.
    ip('-4', 'route', 'add', 'table', ROUTE_TABLE, 'default', 'via', '198.51.100.2', 'dev', TUN)
    ip('-4', 'rule', 'add', 'priority', '17700', 'iif', AP, 'lookup', ROUTE_TABLE)
    run(fw, '-t', 'nat', '-A', 'POSTROUTING', '-s', CLIENT_NET, '-o', TUN, '-j', 'MASQUERADE')
    # Model DHCP advertising the phone itself as DNS. Rewrite only the AP
    # gateway's DNS traffic to the tunnel DNS endpoint, before routing. If
    # the tunnel disappears, the remaining terminal policy blocks the query.
    for proto in ('tcp', 'udp'):
        run(fw, '-t', 'nat', '-I', 'PREROUTING', '1', '-i', AP, '-s', CLIENT_NET,
            '-d', GATEWAY, '-p', proto, '--dport', '53', '-j', 'DNAT', '--to-destination', DEST4)
    run(fw, '-I', 'FORWARD', '1', '-i', TUN, '-o', AP, '-d', CLIENT_NET,
        '-m', 'conntrack', '--ctstate', 'ESTABLISHED,RELATED', '-j', 'ACCEPT')
    run(fw, '-I', 'VPT_LAB_FWD', '1', '-s', CLIENT_NET, '-o', TUN, '-j', 'ACCEPT')


def main():
    if os.geteuid() != 0 or os.readlink('/proc/self/ns/net') == os.readlink('/proc/1/ns/net'):
        raise SystemExit('Refusing to run outside an isolated root Linux network namespace')
    links = [x['ifname'] for x in json.loads(ip('-j', 'link', 'show'))]
    if links != ['lo']:
        raise SystemExit(f'Expected a fresh test namespace with loopback only, found {links}')
    fw = 'iptables-legacy' if '--legacy' in sys.argv else 'iptables'
    children = []
    servers = []
    try:
        client, vpn, physical = [namespace(children) for _ in range(3)]
        ip('link', 'set', 'lo', 'up')
        link(AP, 'vt_client', client, GATEWAY + '/24', CLIENT + '/24')
        link(TUN, 'vt_peer', vpn, '198.51.100.1/30', '198.51.100.2/30')
        link(WAN, 'vt_phy', physical, '198.51.100.5/30', '198.51.100.6/30')
        ip('-6', 'addr', 'add', 'fd00:1::1/64', 'dev', AP, 'nodad')
        ip('-6', 'addr', 'add', 'fd00:1::2/64', 'dev', 'vt_client', 'nodad', ns=client)
        ip('-6', 'addr', 'add', 'fd00:2::1/64', 'dev', WAN, 'nodad')
        ip('-6', 'addr', 'add', 'fd00:2::2/64', 'dev', 'vt_phy', 'nodad', ns=physical)
        # Fixed neighbors in this synthetic topology avoid timing-dependent DAD/ND
        # warm-up affecting the IPv6 positive control.
        for router, peer, ns, router6, peer6 in (
            (AP, 'vt_client', client, 'fd00:1::1', 'fd00:1::2'),
            (WAN, 'vt_phy', physical, 'fd00:2::1', 'fd00:2::2'),
        ):
            router_mac = json.loads(ip('-j', 'link', 'show', 'dev', router))[0]['address']
            peer_mac = json.loads(ip('-j', 'link', 'show', 'dev', peer, ns=ns))[0]['address']
            ip('-6', 'neigh', 'replace', peer6, 'lladdr', peer_mac, 'nud', 'permanent', 'dev', router)
            ip('-6', 'neigh', 'replace', router6, 'lladdr', router_mac, 'nud', 'permanent', 'dev', peer, ns=ns)
        for ns in (vpn, physical):
            ip('addr', 'add', DEST4 + '/32', 'dev', 'lo', ns=ns)
        ip('-6', 'addr', 'add', DEST6 + '/128', 'dev', 'lo', 'nodad', ns=physical)
        ip('route', 'add', 'default', 'via', GATEWAY, ns=client)
        ip('-6', 'route', 'add', 'default', 'via', 'fd00:1::1', ns=client)
        ip('route', 'add', 'default', 'via', '198.51.100.6')
        ip('-6', 'route', 'add', 'default', 'via', 'fd00:2::2')
        ip('-6', 'route', 'add', 'fd00:1::/64', 'via', 'fd00:2::1', ns=physical)
        run('sysctl', '-w', 'net.ipv4.ip_forward=1', 'net.ipv6.conf.all.forwarding=1')
        run(fw, '-t', 'nat', '-A', 'POSTROUTING', '-s', CLIENT_NET, '-o', WAN, '-j', 'MASQUERADE')
        for ns, role, addresses in ((vpn,'vpn',[DEST4]),(physical,'physical',[DEST4,DEST6]),(None,'gateway',[GATEWAY])):
            prefix = [] if ns is None else ['nsenter','-t',str(ns),'-n','--']
            server,_ = launch(prefix+[PYTHON,'-u','-c',SERVER,role]+addresses, children, 'ready')
            servers.append((role,server))
        probe(client, DEST4, 'tcp', 18080, 'baseline-v4', 'physical')
        try:
            probe(client, DEST6, 'udp', 18080, 'baseline-v6', 'physical')
        except AssertionError:
            print('IPv6 baseline diagnostics:')
            for ns in (client, None, physical):
                print(ip('-6', 'route', 'show', ns=ns)); print(ip('-6', 'neigh', 'show', ns=ns))
                print(run('ip6tables-legacy' if fw.endswith('-legacy') else 'ip6tables','-S',ns=ns))
            raise
        probe(client, GATEWAY, 'udp', 53, 'baseline-gateway', 'gateway')
        probe(client, GATEWAY, 'tcp', 18080, 'baseline-local-proxy', 'gateway')
        guards(fw)
        probe(client, DEST4, 'udp', 18080, 'blocked-before-vpn', 'blocked')
        probe(client, GATEWAY, 'udp', 53, 'gateway-dns-before-vpn', 'blocked')
        allow_tunnel(fw)
        for proto in ('tcp','udp'):
            probe(client, DEST4, proto, 18080, f'active-{proto}', 'vpn')
            probe(client, DEST4, proto, 53, f'active-dns-{proto}', 'vpn')
            probe(client, GATEWAY, proto, 53, f'vpn-gateway-dns-{proto}', 'vpn')
        probe(client, GATEWAY, 'tcp', 18080, 'blocked-local-proxy', 'blocked')
        probe(client, DEST6, 'tcp', 18080, 'blocked-ipv6', 'blocked')
        # Real link destruction causes its table entries to disappear. Main still
        # has a reachable physical default, so successful blocking tests fallback.
        ip('link', 'del', TUN)
        for proto in ('tcp','udp'):
            probe(client, DEST4, proto, 18080, f'tunnel-gone-{proto}', 'blocked')
            probe(client, DEST4, proto, 53, f'tunnel-gone-dns-{proto}', 'blocked')
            probe(client, GATEWAY, proto, 53, f'tunnel-gone-gateway-dns-{proto}', 'blocked')
        link(TUN, 'vt_fake', physical, '198.51.100.9/30', '198.51.100.10/30')
        probe(client, DEST4, 'udp', 18080, 'same-name-new-link', 'blocked')
        for role, server in servers:
            server.terminate()
            out,_ = server.communicate(timeout=3)
            tags = {line.split()[-1] for line in out.splitlines() if line.split()}
            expected = {
                'physical': {'baseline-v4','baseline-v6'},
                'gateway': {'baseline-gateway','baseline-local-proxy'},
                'vpn': {'active-tcp','active-udp','active-dns-tcp','active-dns-udp',
                        'vpn-gateway-dns-tcp','vpn-gateway-dns-udp'},
            }[role]
            if tags != expected:
                raise AssertionError(f'{role} saw unexpected traffic: {tags!r} vs {expected!r}')
            print(f'PASS observer {role}: {sorted(tags)}')
    finally:
        for child in reversed(children):
            if child.poll() is None:
                child.send_signal(signal.SIGTERM)
                try:
                    child.wait(timeout=2)
                except sp.TimeoutExpired:
                    child.kill()
                    child.wait()


if __name__ == '__main__':
    main()
