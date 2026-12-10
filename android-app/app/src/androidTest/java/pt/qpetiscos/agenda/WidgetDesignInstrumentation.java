package pt.qpetiscos.agenda;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.os.Bundle;
import android.os.SystemClock;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.RemoteViews;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;
import java.io.File;
import java.io.FileOutputStream;
import java.lang.reflect.Constructor;
import java.lang.reflect.Method;
import java.time.*;
import java.util.UUID;

/** Renders the real RemoteViews on Android. No login, network RPC or user data. */
public final class WidgetDesignInstrumentation extends Instrumentation {
    private static final int WID=1234;
    private static int assertions;
    @Override public void onCreate(Bundle args) { super.onCreate(args); start(); }
    @Override public void onStart() {
        Bundle result=new Bundle();
        final Throwable[] error={null};
        try {
            runOnMainSync(()->{try{runDesign();}catch(Throwable e){error[0]=e;}});
            if(error[0]!=null)throw new AssertionError("Native QA failed",error[0]);
            result.putString("stream","\nB968_NATIVE_QA_PASS assertions="+assertions+"\n");
            finish(Activity.RESULT_OK,result);
        } catch(Throwable e) {
            result.putString("stream","\nB968_NATIVE_QA_FAIL "+android.util.Log.getStackTraceString(e)+"\n");
            finish(Activity.RESULT_CANCELED,result);
        }
    }
    private static void check(boolean ok,String label) {
        if(!ok)throw new AssertionError(label);
        assertions++;
    }
    private static Object construct(Class<?> cls,Class<?>[] types,Object... args)throws Exception {
        Constructor<?> c=cls.getDeclaredConstructor(types);c.setAccessible(true);return c.newInstance(args);
    }
    private static TextView text(View v,int id){return (TextView)v.findViewById(id);}
    private static void noCut(TextView t,String name){
        check(t.getWidth()>0&&t.getHeight()>0&&t.getLayout()!=null,name+" measured");
        for(int i=0;i<t.getLayout().getLineCount();i++)
            check(t.getLayout().getEllipsisCount(i)==0&&t.getLayout().getLineWidth(i)<=t.getWidth()-t.getTotalPaddingLeft()-t.getTotalPaddingRight()+1.0f,name+" not truncated");
        check(t.getLayout().getHeight()<=t.getHeight()-t.getTotalPaddingTop()-t.getTotalPaddingBottom()+1,name+" height");
    }
    private void runDesign()throws Exception {
        Context c=getTargetContext();
        check(BuildConfig.QP_BETA,"TEST package only");
        check(WidgetAgenda.hasNetwork(c),"emulator network capability required for simulated active states");
        c.getSharedPreferences("qp_ui",0).edit().putBoolean("beta_editing",true).commit();
        LocalDate day=LocalDate.now(TablesWidgetModel.LISBON);
        Instant server=day.atTime(20,15).atZone(TablesWidgetModel.LISBON).toInstant();
        String scope=day+"/dinner";
        c.getSharedPreferences("widget_tables",0).edit().putString("w"+WID+"_day",day.toString()).putString("w"+WID+"_service","dinner").commit();
        Class<?> sc=Class.forName("pt.qpetiscos.agenda.TablesWidget$Scope");
        Class<?> snap=Class.forName("pt.qpetiscos.agenda.TablesWidget$Snapshot");
        Class<?> cache=Class.forName("pt.qpetiscos.agenda.TablesWidget$Cached");
        Object scopeObject=construct(sc,new Class<?>[]{Context.class,int.class},c,WID);
        String[] ids=new String[8];JSONArray groups=new JSONArray();
        for(int n=1;n<=8;n++){
            ids[n-1]=UUID.randomUUID().toString();JSONArray members=new JSONArray();
            for(int i=0;i<TablesWidgetModel.G2.length;i++){
                int[] p=TablesWidgetModel.G2[i];if(p[4]!=n)continue;
                members.put(new JSONObject().put("unit_id",TablesWidgetModel.UNITS[i]).put("x",p[0]).put("y",p[1]).put("w",p[2]).put("h",p[3]).put("rotation",0));
            }
            groups.put(new JSONObject().put("id",ids[n-1]).put("number",n).put("members",members));
        }
        JSONArray pending=new JSONArray();
        for(int n:new int[]{2,3})pending.put(new JSONObject().put("id",UUID.randomUUID().toString()).put("group_id",ids[n-1]).put("number",n).put("name","Reserva "+(n==2?"A":"B")).put("time",n==2?"20:15":"20:30").put("updated_at",server.toString()));
        JSONArray occ=new JSONArray().put(new JSONObject().put("id",UUID.randomUUID().toString()).put("group_id",ids[6]).put("walk_in",true).put("name","S/ reserva").put("time","19:45"));
        JSONObject layout=new JSONObject().put("id",UUID.randomUUID().toString()).put("date",day.toString()).put("service","dinner").put("revision",7).put("geometry_version",2).put("groups",groups);
        JSONObject data=new JSONObject().put("server_time",server.toString()).put("cutoff_at",day.atTime(22,0).atZone(TablesWidgetModel.LISBON).toInstant().toString()).put("closed",false).put("layout",layout).put("occupancies",occ).put("pending",pending);
        Object snapshot=construct(snap,new Class<?>[]{JSONObject.class,sc},data,scopeObject);
        Method view=TablesWidget.class.getDeclaredMethod("view",Context.class,int.class,sc,cache,int.class,int.class,boolean.class);view.setAccessible(true);
        // Actual native RemoteViews with fake rows, different sizes and themes.
        render(c,view,scopeObject,cache,snap,scope,ids,0,380,480,5,true,"light","Ocupar sem reserva");
        render(c,view,scopeObject,cache,snap,scope,ids,1,380,480,2,true,"dark","Confirmar chegada");
        render(c,view,scopeObject,cache,snap,scope,ids,2,380,480,7,true,"contrast","Libertar mesa");
        render(c,view,scopeObject,cache,snap,scope,ids,0,460,600,7,true,"occupied-large","Libertar mesa");
        render(c,view,scopeObject,cache,snap,scope,ids,1,220,240,7,true,"occupied-small","Libertar mesa");
        render(c,view,scopeObject,cache,snap,scope,ids,0,220,240,5,true,"compact","Ocupar sem reserva");
        render(c,view,scopeObject,cache,snap,scope,ids,0,460,600,5,true,"large","Ocupar sem reserva");
        render(c,view,scopeObject,cache,snap,scope,ids,0,380,480,5,false,"offline","");
        check(TablesWidgetModel.service(day.atTime(14,59).atZone(TablesWidgetModel.LISBON).toInstant()).equals("lunch"),"14:59 lunch");
        check(TablesWidgetModel.service(day.atTime(15,0).atZone(TablesWidgetModel.LISBON).toInstant()).equals("dinner"),"15:00 dinner");
        check(!TablesWidgetModel.active(day.atTime(22,0).atZone(TablesWidgetModel.LISBON).toInstant(),day,"dinner"),"22:00 closed");
        for(String state:new String[]{"free","reserved","occupied"}){
            String expected=state.equals("free")?"occupy":state.equals("reserved")?"arrive":"release";
            check(TablesWidgetModel.action(state,true,true,true,true).equals(expected),"action "+state);
            check(TablesWidgetModel.action(state,false,true,true,true).isEmpty(),"historical "+state);
            check(TablesWidgetModel.action(state,true,false,true,true).isEmpty(),"stale "+state);
            check(TablesWidgetModel.action(state,true,true,false,true).isEmpty(),"offline "+state);
            check(TablesWidgetModel.action(state,true,true,true,false).isEmpty(),"read only "+state);
        }
    }
    private void render(Context c,Method view,Object sc,Class<?> cache,Object snap,String scope,String[] ids,int theme,int width,int height,int number,boolean online,String name,String expectedAction)throws Exception {
        c.getSharedPreferences("widget_theme",0).edit().putInt("theme"+WID,theme).commit();
        c.getSharedPreferences("widget_tables",0).edit().putInt("w"+WID+"_selected",number).putString("w"+WID+"_selectedScope",scope).putString("w"+WID+"_selectedGroup",ids[number-1]).commit();
        Object cached=construct(cache,new Class<?>[]{snap.getClass(),long.class,long.class,boolean.class},snap,SystemClock.elapsedRealtime(),System.currentTimeMillis(),online);
        RemoteViews rv=(RemoteViews)view.invoke(null,c,WID,sc,cached,width,height,true);
        FrameLayout host=new FrameLayout(c);View widget=rv.apply(c,host);
        host.addView(widget,new FrameLayout.LayoutParams(-1,-1));
        // Profile name is a sample, not a forged authenticated session.
        text(widget,R.id.tw_actor).setText("MIGUEL");
        float density=c.getResources().getDisplayMetrics().density;
        int wp=Math.round(width*density),hp=Math.round(height*density);
        host.measure(View.MeasureSpec.makeMeasureSpec(wp,View.MeasureSpec.EXACTLY),View.MeasureSpec.makeMeasureSpec(hp,View.MeasureSpec.EXACTLY));host.layout(0,0,wp,hp);
        int fg=theme==0?0xff402817:theme==1?Color.WHITE:Color.BLACK;
        check(text(widget,R.id.tw_title).getCurrentTextColor()==fg,name+" title contrast");
        check(text(widget,R.id.tw_title).getTypeface().isBold(),name+" title bold");
        check(text(widget,R.id.tw_date).getTypeface().isBold(),name+" date bold");
        check(text(widget,R.id.tw_actor).getTypeface().isBold(),name+" actor bold");
        check(widget.getBackground()!=null,name+" shared root");
        check(widget.findViewById(R.id.widget_test_banner).getVisibility()==View.VISIBLE,name+" DEV banner");
        check(widget.findViewById(R.id.tw_refresh) instanceof ImageView&&((ImageView)widget.findViewById(R.id.tw_refresh)).getDrawable()!=null,name+" refresh vector");
        check(widget.findViewById(R.id.tw_open) instanceof ImageView&&((ImageView)widget.findViewById(R.id.tw_open)).getDrawable()!=null,name+" open vector");
        for(int id:new int[]{R.id.tw_title,R.id.tw_date,R.id.tw_actor,R.id.tw_free,R.id.tw_reserved,R.id.tw_occupied,R.id.tw_lunch_label,R.id.tw_dinner_label,R.id.tw_today_label})noCut(text(widget,id),name+" id="+id);
        View floor=widget.findViewById(R.id.tw_floor), footer=widget.findViewById(R.id.tw_status);
        check(floor.getHeight()>0&&floor.getBottom()<=widget.getHeight(),name+" floor in bounds");
        int[] loc=new int[2];footer.getLocationInWindow(loc);check(loc[1]+footer.getHeight()<=hp+1,name+" footer in bounds");
        if(online){
            check(text(widget,R.id.tw_free).getText().toString().startsWith("5"),name+" free");
            check(text(widget,R.id.tw_reserved).getText().toString().startsWith("2"),name+" reserved");
            check(text(widget,R.id.tw_occupied).getText().toString().startsWith("1"),name+" occupied");
            check(expectedAction.contentEquals(widget.findViewById(R.id.tw_action).getContentDescription()),name+" correct action");
            ViewGroup targets=(ViewGroup)widget.findViewById(R.id.tw_targets);
            boolean fallback=widget.findViewById(R.id.tw_fallback).getVisibility()==View.VISIBLE;
            check(targets.getChildCount()>=9,name+" table hit targets");
            check(fallback?widget.findViewById(R.id.tw_action).getVisibility()==View.VISIBLE:targets.getChildCount()>=10||widget.findViewById(R.id.tw_action).getVisibility()==View.VISIBLE,name+" action accessible");
            if(number==7){View order=widget.findViewById(R.id.tw_order),release=widget.findViewById(R.id.tw_action);boolean footerPair=order.getVisibility()==View.VISIBLE&&release.getVisibility()==View.VISIBLE&&order.hasOnClickListeners()&&release.hasOnClickListeners()&&order.getWidth()>0&&release.getWidth()>0;boolean mapOrder=false,mapRelease=false;for(int j=0;j<targets.getChildCount();j++){View t=targets.getChildAt(j).findViewById(R.id.tw_hit);if(t==null)continue;String desc=String.valueOf(t.getContentDescription());if(t.hasOnClickListeners()&&t.getWidth()>0&&t.getHeight()>0){if(desc.equals("Abrir pedido"))mapOrder=true;if(desc.equals("Libertar mesa"))mapRelease=true;}}check(footerPair||(mapOrder&&mapRelease),name+" two independent visible clickable controls");}else check(widget.findViewById(R.id.tw_order).getVisibility()!=View.VISIBLE,name+" no order on nonoccupied table");
        }else{
            check(widget.findViewById(R.id.tw_action).getVisibility()!=View.VISIBLE,name+" no unsafe action");
            check(widget.findViewById(R.id.tw_order).getVisibility()!=View.VISIBLE,name+" no unsafe order");
            check(text(widget,R.id.tw_free).getText().toString().startsWith("—"),name+" unavailable counts");
        }
        Bitmap b=Bitmap.createBitmap(wp,hp,Bitmap.Config.ARGB_8888);host.draw(new Canvas(b));
        try(FileOutputStream file=new FileOutputStream(new File(c.getCacheDir(),"widget-b962-"+name+".png"))){if(!b.compress(Bitmap.CompressFormat.PNG,100,file))throw new IllegalStateException("PNG");}
        b.recycle();
    }
}
