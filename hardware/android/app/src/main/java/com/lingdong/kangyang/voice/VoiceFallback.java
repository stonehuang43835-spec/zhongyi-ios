package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;
import android.view.inputmethod.InputMethodManager;
import android.widget.EditText;

/**
 * 语音识别可用性检查与无服务兜底（task-58 P0）。
 *
 * <p>根因：targetSdk 34 包可见性需在 AndroidManifest.xml 的 &lt;queries&gt; 声明
 * RecognitionService/RECOGNIZE_SPEECH，否则真实手机有语音服务也会被判定不可用。</p>
 *
 * <p>所有麦克风入口（VoiceActivity / ChatFragment / DailyReportActivity）统一走
 * {@link #isRecognitionAvailable(Context)}；不可用时弹「语音暂不可用」对话框并引导改用文字输入，
 * 不再只 toast 死提示。</p>
 */
public final class VoiceFallback {
    private VoiceFallback() {
    }

    /** 是否有可用的系统语音识别服务（查询需要 manifest queries 可见性声明）。 */
    public static boolean isRecognitionAvailable(Context context) {
        if (context == null) return false;
        try {
            if (SpeechRecognizer.isRecognitionAvailable(context)) return true;
        } catch (Throwable ignored) {
        }
        try {
            return context.getPackageManager().resolveActivity(
                    new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH), 0) != null;
        } catch (Throwable ignored) {
            return false;
        }
    }

    /** VoiceActivity：无服务时弹对话框，「改用文字提问」跳聊天页并聚焦输入框。 */
    public static void showUnavailable(Activity activity) {
        showUnavailable(activity, () -> openTextChat(activity));
    }

    /** 通用兜底：不可用弹「语音暂不可用」+「改用文字提问」/「取消」。 */
    public static void showUnavailable(Activity activity, Runnable onUseText) {
        if (activity == null || activity.isFinishing()) return;
        final Runnable useText = onUseText == null ? () -> { } : onUseText;
        new androidx.appcompat.app.AlertDialog.Builder(activity)
                .setTitle(activity.getString(R.string.voice_unavailable_title))
                .setMessage(activity.getString(R.string.voice_unavailable_message))
                .setPositiveButton(activity.getString(R.string.voice_use_text), (dialog, which) -> {
                    dialog.dismiss();
                    useText.run();
                })
                .setNegativeButton(android.R.string.cancel, null)
                .show();
    }

    /** 识别过程中的可操作错误提示（网络/服务忙/无法识别）。 */
    public static void showError(Activity activity, int errorCode, Runnable onUseText) {
        if (activity == null || activity.isFinishing()) return;
        String message;
        if (!isRecognitionAvailable(activity)) {
            message = activity.getString(R.string.voice_unavailable_message);
        } else if (errorCode == SpeechRecognizer.ERROR_NETWORK
                || errorCode == SpeechRecognizer.ERROR_NETWORK_TIMEOUT
                || errorCode == SpeechRecognizer.ERROR_SERVER) {
            message = activity.getString(R.string.voice_error_message)
                    + "\n" + activity.getString(R.string.voice_unavailable_message);
        } else {
            message = activity.getString(R.string.voice_error_message);
        }
        final Runnable useText = onUseText == null ? () -> { } : onUseText;
        new androidx.appcompat.app.AlertDialog.Builder(activity)
                .setTitle(activity.getString(R.string.voice_unavailable_title))
                .setMessage(message)
                .setPositiveButton(activity.getString(R.string.voice_use_text), (dialog, which) -> {
                    dialog.dismiss();
                    useText.run();
                })
                .setNegativeButton(android.R.string.cancel, null)
                .show();
    }

    /** 跳聊天页（tab=1）并请求 ChatFragment 聚焦输入框、弹出键盘。 */
    public static void openTextChat(Activity activity) {
        if (activity == null) return;
        ChatFragment.requestInputFocus = true;
        Intent intent = new Intent(activity, MainActivity.class);
        intent.putExtra("tab", 1);
        intent.putExtra("focus_chat_input", true);
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        activity.startActivity(intent);
        activity.finish();
    }

    /** 让输入框获得焦点并弹出键盘（每日上报等就地文字输入兜底）。 */
    public static void focusInput(Activity activity, EditText input) {
        if (activity == null || input == null) return;
        input.setFocusableInTouchMode(true);
        input.requestFocus();
        input.postDelayed(() -> {
            try {
                input.requestFocus();
                android.view.inputmethod.InputMethodManager manager =
                        (InputMethodManager) activity.getSystemService(Context.INPUT_METHOD_SERVICE);
                if (manager != null) {
                    manager.showSoftInput(input, InputMethodManager.SHOW_FORCED);
                }
            } catch (Throwable ignored) {
            }
        }, 250);
    }
}
