package tn.isetbizerte.mangeoire_eleveur

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/** Android foreground polling keeps admin messages timely while the farmer app is closed. */
class AdminMessageService : Service() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var pollJob: Job? = null

    override fun onCreate() {
        super.onCreate()
        Alertes.creerCanal(this)
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
        } else 0
        ServiceCompat.startForeground(this, SERVICE_ID, Alertes.surveillanceAdmin(this), type)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!Alertes.permissionAccordee(this)) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        if (pollJob?.isActive != true) {
            pollJob = scope.launch {
                while (isActive && Alertes.permissionAccordee(this@AdminMessageService)) {
                    try {
                        AdminMessageSync.check(applicationContext)
                    } catch (error: Exception) {
                        Log.w(TAG, "Admin message check failed; will retry", error)
                    }
                    try {
                        delay(POLL_INTERVAL_MS)
                    } catch (_: CancellationException) {
                        return@launch
                    }
                }
                stopSelf()
            }
        }
        return START_STICKY
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        private const val TAG = "MangeoireMessages"
        private const val SERVICE_ID = 9102
        private const val POLL_INTERVAL_MS = 30_000L

        fun start(context: Context) {
            if (!Alertes.permissionAccordee(context)) return
            ContextCompat.startForegroundService(context, Intent(context, AdminMessageService::class.java))
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, AdminMessageService::class.java))
        }
    }
}
