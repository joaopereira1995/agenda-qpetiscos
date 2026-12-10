package pt.qpetiscos.agenda;

import java.time.*;

/** Pure, deterministic rules shared by the widget renderer and its tests. */
final class TablesWidgetModel {
    static final ZoneId LISBON=ZoneId.of("Europe/Lisbon");
    static final String[] UNITS={"a","b","2","3","4","5","6","7","8"};
    // x, y, width, height, initial table number. Geometry versions are immutable.
    static final int[][] G1={{156,40,46,46,1},{156,86,46,46,1},{10,58,92,46,2},{10,145,92,46,3},{44,210,46,108,4},{10,334,92,46,5},{30,402,46,46,6},{145,378,46,92,7},{194,207,46,46,8}};
    static final int[][] G2={{156,40,46,46,1},{156,86,46,46,1},{10,58,92,46,2},{10,145,92,46,3},{36,226,46,92,4},{10,358,92,46,5},{38,436,46,46,6},{145,423,46,92,7},{239,230,46,46,8}};
    static int[][] catalog(int v){if(v==1)return G1;if(v==2)return G2;throw new IllegalArgumentException("geometry");}
    static int right(int v){catalog(v);return v==2?285:240;}
    static int bottom(int v){catalog(v);return v==2?515:480;}
    static String service(Instant time){return time.atZone(LISBON).toLocalTime().isBefore(LocalTime.of(15,0))?"lunch":"dinner";}
    static boolean active(Instant time,LocalDate day,String service){ZonedDateTime z=time.atZone(LISBON);return z.toLocalDate().equals(day)&&service(time).equals(service)&&z.toLocalTime().isBefore(LocalTime.of(22,0));}
    static Instant nextBoundary(Instant now){ZonedDateTime z=now.atZone(LISBON);LocalDate d=z.toLocalDate();for(LocalTime t:new LocalTime[]{LocalTime.of(15,0),LocalTime.of(22,0)}){Instant i=d.atTime(t).atZone(LISBON).toInstant();if(i.isAfter(now))return i;}return d.plusDays(1).atStartOfDay(LISBON).toInstant();}
    static String action(String state,boolean current,boolean fresh,boolean network,boolean writable){if(!current||!fresh||!network||!writable)return "";switch(state){case "free":return "occupy";case "reserved":return "arrive";case "occupied":return "release";default:return "";}}
    static boolean validRect(int v,int x,int y,int w,int h){return w>0&&h>0&&x>=10&&y>=40&&x+w<=330&&y+h<=bottom(v)&&!(x+w>right(v)&&y+h>94);}
    static boolean overlap(int[] a,int[] b){return a[0]<b[0]+b[2]&&a[0]+a[2]>b[0]&&a[1]<b[1]+b[3]&&a[1]+a[3]>b[1];}
    private TablesWidgetModel(){}

    // Missing/stale order metadata must never enable a direct release.
    static boolean releaseNeedsApp(boolean unknown,String groupId,String activeGroupJson){
        if(unknown||groupId==null||groupId.isEmpty()||activeGroupJson==null)return true;
        return activeGroupJson.contains("\""+groupId+"\"");
    }
}
