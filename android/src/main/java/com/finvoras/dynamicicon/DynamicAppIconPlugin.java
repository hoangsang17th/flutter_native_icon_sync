package com.finvoras.dynamicicon;

import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ActivityInfo;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.os.Build;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.Map;

public final class DynamicAppIconPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    private static final String KEY = "com.finvoras.dynamicicon.name";
    private static final String DEFAULT = "default";
    private MethodChannel channel;
    private Context context;

    @Override public void onAttachedToEngine(FlutterPluginBinding binding) {
        context = binding.getApplicationContext();
        channel = new MethodChannel(binding.getBinaryMessenger(), "com.finvoras/dynamic_app_icon");
        channel.setMethodCallHandler(this);
    }

    @Override public void onDetachedFromEngine(FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        channel = null;
        context = null;
    }

    // Restrict changes to explicitly marked launcher entries of the host app.
    @SuppressWarnings("deprecation")
    private Map<String, ActivityInfo> icons(PackageManager pm) {
        Intent intent = new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                .setPackage(context.getPackageName());
        Map<String, ActivityInfo> icons = new LinkedHashMap<>();
        for (ResolveInfo info : pm.queryIntentActivities(intent,
                PackageManager.GET_META_DATA | PackageManager.MATCH_DISABLED_COMPONENTS)) {
            ActivityInfo entry = info.activityInfo;
            if (entry.metaData == null || !entry.exported) continue;
            String name = entry.metaData.getString(KEY);
            if (name == null || name.isEmpty()) continue;
            if (icons.put(name, entry) != null) {
                throw new IllegalStateException("Duplicate launcher icon name: " + name);
            }
        }
        return icons;
    }

    private boolean enabled(PackageManager pm, ActivityInfo entry) {
        int state = pm.getComponentEnabledSetting(new ComponentName(entry.packageName, entry.name));
        return state == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
                ? entry.enabled : state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED;
    }

    private void select(PackageManager pm, Map<String, ActivityInfo> icons, String target) {
        Map<ComponentName, Integer> changes = new LinkedHashMap<>();
        ActivityInfo chosen = icons.get(target);
        if (!enabled(pm, chosen)) {
            changes.put(new ComponentName(chosen.packageName, chosen.name),
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED);
        }
        for (ActivityInfo entry : icons.values()) {
            if (entry != chosen && enabled(pm, entry)) {
                changes.put(new ComponentName(entry.packageName, entry.name),
                        PackageManager.COMPONENT_ENABLED_STATE_DISABLED);
            }
        }
        if (changes.isEmpty()) return;
        if (Build.VERSION.SDK_INT >= 33) {
            ArrayList<PackageManager.ComponentEnabledSetting> batch = new ArrayList<>();
            for (Map.Entry<ComponentName, Integer> change : changes.entrySet()) {
                batch.add(new PackageManager.ComponentEnabledSetting(
                        change.getKey(), change.getValue(), PackageManager.DONT_KILL_APP));
            }
            pm.setComponentEnabledSettings(batch);
        } else {
            // Enable the destination first so a failure cannot remove every entry.
            for (Map.Entry<ComponentName, Integer> change : changes.entrySet()) {
                pm.setComponentEnabledSetting(change.getKey(), change.getValue(), PackageManager.DONT_KILL_APP);
            }
        }
    }

    @Override public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        try {
            PackageManager pm = context.getPackageManager();
            Map<String, ActivityInfo> icons = icons(pm);
            boolean valid = icons.containsKey(DEFAULT) && icons.size() > 1;
            if ("isSupported".equals(call.method)) {
                result.success(valid);
            } else if (!valid) {
                result.error("unsupported", "Declare default and alternate launcher entries", null);
            } else if ("current".equals(call.method)) {
                String current = null;
                for (Map.Entry<String, ActivityInfo> icon : icons.entrySet()) {
                    if (!enabled(pm, icon.getValue())) continue;
                    if (current != null) throw new IllegalStateException("Multiple active launcher icons");
                    current = icon.getKey();
                }
                if (current == null) throw new IllegalStateException("No active launcher icon");
                result.success(DEFAULT.equals(current) ? null : current);
            } else if ("setIcon".equals(call.method)) {
                String target = call.arguments == null ? DEFAULT : (String) call.arguments;
                if (!icons.containsKey(target)) {
                    result.error("unknown_icon", "Unknown launcher icon: " + target, null);
                    return;
                }
                select(pm, icons, target);
                result.success(null);
            } else {
                result.notImplemented();
            }
        } catch (RuntimeException error) {
            result.error("launcher", error.getMessage(), null);
        }
    }
}
