package pt.qpetiscos.agenda;
import android.app.job.*;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
public class WidgetJob extends JobService {
 private final Set<JobParameters> active=ConcurrentHashMap.newKeySet();
 public boolean onStartJob(JobParameters p){active.add(p);WidgetAgenda.refreshJob(getApplicationContext(),p,()->active.contains(p),retry->{new android.os.Handler(android.os.Looper.getMainLooper()).post(()->{if(active.remove(p))jobFinished(p,retry);});});return true;}
 public boolean onStopJob(JobParameters p){active.remove(p);return true;}
}
