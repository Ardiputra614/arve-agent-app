package id.arve.arve_agent_app

import android.app.Application

class MainApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        Push.start(this)
    }
}
