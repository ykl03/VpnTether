public class Dump {
    public static void main(String[] a) throws Exception {
        java.lang.reflect.Method m =
                Class.forName("com.vpnTether.session.StaleSessionCleanup").getDeclaredMethod("script");
        m.setAccessible(true);
        System.out.println(m.invoke(null));
    }
}