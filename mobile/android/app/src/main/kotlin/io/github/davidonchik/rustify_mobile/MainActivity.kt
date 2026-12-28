package io.github.davidonchik.rustify_mobile

import android.content.Context
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity

class MainActivity : AudioServiceActivity() {
    companion object {
        init {
            System.loadLibrary("rustify_ffi")
        }
    }

    private external fun initRustContext(context: Context)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        initRustContext(applicationContext)
    }
}
