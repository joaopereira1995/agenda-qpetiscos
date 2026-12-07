package pt.qpetiscos.agenda;

/** Immutable human attribution captured when the widget action is received. */
final class WidgetProfileActor {
    final String uid, device, profile, environment;
    private WidgetProfileActor(String uid,String device,String profile,String environment){
        this.uid=uid;this.device=device;this.profile=profile;this.environment=environment;
    }
    static boolean validProfile(String p){return "pc".equals(p)||"joao".equals(p)||"miguel".equals(p)||"dores".equals(p)||"carlos".equals(p);}
    static boolean uuid(String value){return value!=null&&value.matches("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}");}
    static WidgetProfileActor capture(String uid,String device,String profile,String environment,String expected,boolean readOnly){
        if(readOnly||!uuid(uid)||!uuid(device)||!validProfile(profile)||expected==null||!expected.equals(environment))return null;
        return new WidgetProfileActor(uid,device,profile,environment);
    }
    // Switching to another valid profile must not reattribute an already queued action.
    boolean matches(String uid,String device,String current,String environment,boolean readOnly){
        return !readOnly&&this.uid.equals(uid)&&this.device.equals(device)&&this.environment.equals(environment)&&validProfile(current);
    }
}
