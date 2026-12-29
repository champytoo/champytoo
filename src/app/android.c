/* What only Java can tell or do on Android: see `tools/packages/android/ChampyTooActivity.java`. */
#include <jni.h>

extern void *SDL_GetAndroidJNIEnv(void);
extern void *SDL_GetAndroidActivity(void);

/* Call a routine of the activity that needs nothing and returns whether it is so. */
static int ask_activity(const char *name) {
  JNIEnv *java = SDL_GetAndroidJNIEnv();
  jobject activity = SDL_GetAndroidActivity();
  jclass kind = (*java)->GetObjectClass(java, activity);
  int answer = (*java)->CallBooleanMethod(java, activity, (*java)->GetMethodID(java, kind, name, "()Z"));
  (*java)->DeleteLocalRef(java, kind);
  (*java)->DeleteLocalRef(java, activity);
  return answer;
}

int champytoo_may_read_files(void) { return ask_activity("mayReadFiles"); }
int champytoo_open_file_settings(void) { return ask_activity("openFileSettings"); }
