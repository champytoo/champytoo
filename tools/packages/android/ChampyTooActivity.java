package io.github.champytoo.champytoo;

import android.Manifest;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.os.Process;
import android.provider.Settings;
import android.system.ErrnoException;
import android.system.Os;
import org.libsdl.app.SDLActivity;

/** Starts the game. SDL's own activity does nearly everything; this adds what is ours. */
public class ChampyTooActivity extends SDLActivity {
  @Override
  protected String[] getLibraries() {
    return new String[] {"SDL3", "champytoo"};
  }

  /** The program and SDL look for these when they begin. */
  @Override
  protected void onCreate(Bundle state) {
    try {
      Os.setenv("HOME", Environment.getExternalStorageDirectory().getPath(), true);
      Os.setenv("SDL_ORIENTATIONS", "LandscapeLeft LandscapeRight", true);
      // The device's own button for that goes back in the game, and does not end it.
      Os.setenv("SDL_ANDROID_TRAP_BACK_BUTTON", "1", true);
    } catch (ErrnoException error) {
      throw new IllegalStateException(error);
    }
    super.onCreate(state);
    // With a keyboard, Android would draw a frame around the whole game.
    if (mSurface != null) mSurface.setDefaultFocusHighlightEnabled(false);
  }

  /** The program can only begin once, so nothing of it may stay when it has ended. */
  @Override
  protected void onDestroy() {
    super.onDestroy();
    Process.killProcess(Process.myPid());
  }

  /** The program calls this from `src/app/android.c`. */
  public boolean mayReadFiles() {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) return Environment.isExternalStorageManager();
    return checkSelfPermission(Manifest.permission.READ_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED;
  }

  /** And this too. Before Android 11 a question of the system was enough. */
  public boolean openFileSettings() {
    runOnUiThread(() -> {
      if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
        requestPermissions(new String[] {Manifest.permission.READ_EXTERNAL_STORAGE}, 0);
        return;
      }
      Uri program = Uri.parse("package:" + getPackageName());
      try {
        startActivity(new Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION, program));
      } catch (android.content.ActivityNotFoundException error) { // then the page with all programs
        startActivity(new Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION));
      }
    });
    return true;
  }
}
