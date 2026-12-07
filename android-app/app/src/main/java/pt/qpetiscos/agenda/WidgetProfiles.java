package pt.qpetiscos.agenda;

import android.content.Context;
import android.content.SharedPreferences;
import android.widget.Toast;
import org.json.JSONObject;
import java.io.IOException;

/** Profile lives in the existing account/device session; not an auth credential. */
final class WidgetProfiles {
    static final Object LOCK=new Object();
    // Fail closed on a local persistence failure; retry persistence in the next WebView sync.
    static boolean storageBlocked=false;
    static final String ENV=BuildConfig.QP_BETA?"TEST":"PROD";
    static SharedPreferences prefs(Context c){return c.getSharedPreferences("widget_session",0);}
    static void normalize(JSONObject s)throws Exception{
        String p=s.optString("profile","");
        s.put("profile",WidgetProfileActor.validProfile(p)?p:"").put("profile_environment",ENV);
    }
    // Invoked synchronously at selection time, even without network access.
    // Never attach a profile to a different account/device. Invalidate the old actor instead.
    static boolean publish(Context c,String uid,String device,String profile)throws Exception{
        synchronized(LOCK){
            String raw=prefs(c).getString("session","");if(raw.isEmpty())return false;
            JSONObject s=new JSONObject(raw);
            String storedEnv=s.optString("profile_environment","");
            boolean sameEnv=storedEnv.isEmpty()||ENV.equals(storedEnv);
            String next=sameEnv&&uid.equals(s.optString("uid"))&&device.equals(s.optString("device"))&&WidgetProfileActor.uuid(uid)&&WidgetProfileActor.uuid(device)&&WidgetProfileActor.validProfile(profile)?profile:"";
            // A foreign-environment session cannot be promoted by a profile-only update.
            String nextEnv=sameEnv?ENV:storedEnv;
            if(!storageBlocked&&next.equals(s.optString("profile"))&&nextEnv.equals(storedEnv))return false;
            s.put("profile",next).put("profile_environment",nextEnv);
            storageBlocked=true;
            if(!prefs(c).edit().putString("session",s.toString()).commit())throw new IOException("PROFILE_STORAGE_FAILED");
            storageBlocked=false;return true;
        }
    }
    static WidgetProfileActor capture(Context c){
        synchronized(LOCK){try{
            if(storageBlocked)return null;
            JSONObject s=WidgetAuth.appSession(c);
            return WidgetProfileActor.capture(s.optString("uid"),s.optString("device"),s.optString("profile"),s.optString("profile_environment"),ENV,WidgetAgenda.readOnly(c));
        }catch(Exception e){return null;}}
    }
    static boolean validFor(Context c,WidgetProfileActor a,JSONObject auth){
        WidgetProfileActor now=capture(c);
        return a!=null&&now!=null&&a.matches(now.uid,now.device,now.profile,now.environment,WidgetAgenda.readOnly(c))&&a.uid.equals(auth.optString("uid"))&&a.device.equals(auth.optString("device"));
    }
    static boolean sameDevice(Context c,JSONObject auth){try{JSONObject s=WidgetAuth.appSession(c);return s.optString("uid").equals(auth.optString("uid"))&&s.optString("device").equals(auth.optString("device"));}catch(Exception e){return false;}}
    static void selectInApp(Context c,int wid){
        Toast.makeText(c,"Seleciona um perfil na Agenda para continuar",Toast.LENGTH_SHORT).show();
        try{WidgetAgenda.open(c,wid,"qp=profile").send();}catch(Exception ignored){}
    }
}
