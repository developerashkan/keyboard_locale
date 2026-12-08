package io.github.developerashkan.keyboard_language;

import android.content.Context;
import android.database.ContentObserver;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodManager;
import android.view.inputmethod.InputMethodSubtype;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * Reads the keyboard language from the current input method subtype.
 *
 * <p>Android has no public broadcast for subtype changes, so changes are found by observing the
 * secure settings that hold the default input method and its subtype, with a one-second check as a
 * backstop while someone listens. Apps cannot switch the keyboard on Android; the Dart side uses
 * {@code TextField.hintLocales} (EditorInfo#hintLocales) instead.
 */
public class KeyboardLanguagePlugin implements FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
  private static final long POLL_MS = 1000;

  private Context context;
  private InputMethodManager imm;
  private MethodChannel methodChannel;
  private EventChannel eventChannel;
  private final Handler handler = new Handler(Looper.getMainLooper());
  @Nullable private EventChannel.EventSink sink;
  @Nullable private ContentObserver observer;
  @Nullable private Map<String, Object> lastSent;
  private boolean sentOnce;

  private final Runnable poll = new Runnable() {
    @Override
    public void run() {
      emitIfChanged();
      if (sink != null) handler.postDelayed(this, POLL_MS);
    }
  };

  @Override
  public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
    context = binding.getApplicationContext();
    imm = (InputMethodManager) context.getSystemService(Context.INPUT_METHOD_SERVICE);
    methodChannel = new MethodChannel(binding.getBinaryMessenger(), "keyboard_language");
    methodChannel.setMethodCallHandler(this);
    eventChannel = new EventChannel(binding.getBinaryMessenger(), "keyboard_language/changes");
    eventChannel.setStreamHandler(this);
  }

  @Override
  public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
    onCancel(null);
    methodChannel.setMethodCallHandler(null);
    eventChannel.setStreamHandler(null);
  }

  @Override
  public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
    try {
      switch (call.method) {
        case "current":
          result.success(current());
          break;
        case "available":
          result.success(available());
          break;
        case "select":
          // Apps can't switch the keyboard; TextField.hintLocales does it.
          result.success(false);
          break;
        case "reset":
          result.success(null);
          break;
        case "capabilities":
          Map<String, Object> caps = new HashMap<>();
          caps.put("read", true);
          caps.put("listen", true);
          caps.put("available", true);
          caps.put("switching", "hint");
          caps.put("backend", "imm");
          result.success(caps);
          break;
        default:
          result.notImplemented();
      }
    } catch (RuntimeException e) {
      result.error("keyboard_language", e.toString(), null);
    }
  }

  @Nullable
  private String defaultImeId() {
    try {
      return Settings.Secure.getString(context.getContentResolver(), Settings.Secure.DEFAULT_INPUT_METHOD);
    } catch (RuntimeException e) {
      return null;
    }
  }

  @Nullable
  private InputMethodInfo findIme(@Nullable String id) {
    List<InputMethodInfo> list = imm.getEnabledInputMethodList();
    if (list == null) return null;
    for (InputMethodInfo info : list) {
      if (info.getId().equals(id)) return info;
    }
    return null;
  }

  @Nullable
  private static String tagOf(InputMethodSubtype subtype) {
    String tag = null;
    if (Build.VERSION.SDK_INT >= 24) tag = subtype.getLanguageTag();
    if (tag == null || tag.isEmpty()) {
      @SuppressWarnings("deprecation")
      String locale = subtype.getLocale();
      tag = locale;
    }
    return tag == null || tag.isEmpty() ? null : tag.replace('_', '-');
  }

  @Nullable
  private Map<String, Object> toMap(@Nullable InputMethodInfo ime, InputMethodSubtype subtype) {
    String tag = tagOf(subtype);
    if (tag == null) return null;
    Map<String, Object> map = new HashMap<>();
    map.put("tag", tag);
    String name = null;
    if (ime != null) {
      try {
        CharSequence label = subtype.getDisplayName(context, ime.getPackageName(), ime.getServiceInfo().applicationInfo);
        if (label != null) name = label.toString();
      } catch (RuntimeException ignored) {
        // Some keyboards ship subtypes without a label.
      }
    }
    map.put("name", name);
    map.put("id", (ime == null ? "" : ime.getId()) + "#" + subtype.hashCode());
    return map;
  }

  @Nullable
  private Map<String, Object> current() {
    InputMethodSubtype subtype = imm.getCurrentInputMethodSubtype();
    if (subtype == null) return null;
    return toMap(findIme(defaultImeId()), subtype);
  }

  private List<Map<String, Object>> available() {
    List<Map<String, Object>> out = new ArrayList<>();
    List<InputMethodInfo> imes = imm.getEnabledInputMethodList();
    if (imes == null) return out;
    for (InputMethodInfo ime : imes) {
      List<InputMethodSubtype> subtypes = imm.getEnabledInputMethodSubtypeList(ime, true);
      if (subtypes == null) continue;
      for (InputMethodSubtype subtype : subtypes) {
        if (!"keyboard".equals(subtype.getMode())) continue;
        Map<String, Object> map = toMap(ime, subtype);
        if (map != null) out.add(map);
      }
    }
    return out;
  }

  private void emitIfChanged() {
    if (sink == null) return;
    Map<String, Object> now;
    try {
      now = current();
    } catch (RuntimeException e) {
      return;
    }
    if (sentOnce && Objects.equals(now, lastSent)) return;
    sentOnce = true;
    lastSent = now;
    sink.success(now);
  }

  @Override
  public void onListen(Object arguments, EventChannel.EventSink events) {
    sink = events;
    sentOnce = false;
    observer = new ContentObserver(handler) {
      @Override
      public void onChange(boolean selfChange) {
        emitIfChanged();
      }
    };
    for (String key : new String[] {"selected_input_method_subtype", Settings.Secure.DEFAULT_INPUT_METHOD}) {
      try {
        Uri uri = Settings.Secure.getUriFor(key);
        context.getContentResolver().registerContentObserver(uri, false, observer);
      } catch (RuntimeException ignored) {
        // The one-second check still covers this key.
      }
    }
    handler.post(poll);
  }

  @Override
  public void onCancel(Object arguments) {
    sink = null;
    handler.removeCallbacks(poll);
    if (observer != null) {
      context.getContentResolver().unregisterContentObserver(observer);
      observer = null;
    }
  }
}
