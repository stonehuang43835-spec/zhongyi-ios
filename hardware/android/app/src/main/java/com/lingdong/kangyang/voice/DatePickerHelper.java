package com.lingdong.kangyang.voice;

import android.app.AlertDialog;
import android.content.Context;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.NumberPicker;
import android.widget.TextView;

import java.text.SimpleDateFormat;
import java.util.Calendar;
import java.util.Date;
import java.util.Locale;

/** 全局日期选择：年/月/日三个滚轮，保证都能直接选择。 */
public final class DatePickerHelper {
    public interface Callback {
        void onPicked(String yyyyMMdd);
    }

    private DatePickerHelper() {
    }

    public static void show(Context context, String initial, Callback callback) {
        final Calendar calendar = Calendar.getInstance();
        int initYear = 1990;
        int initMonth = 1;
        int initDay = 1;
        if (initial != null && !initial.trim().isEmpty()) {
            try {
                Date date = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).parse(initial.trim());
                if (date != null) {
                    calendar.setTime(date);
                    initYear = calendar.get(Calendar.YEAR);
                    initMonth = calendar.get(Calendar.MONTH) + 1;
                    initDay = calendar.get(Calendar.DAY_OF_MONTH);
                }
            } catch (Throwable ignored) {
            }
        }
        final int currentYear = Calendar.getInstance().get(Calendar.YEAR);
        initYear = Math.max(1900, Math.min(currentYear, initYear));

        LinearLayout box = new LinearLayout(context);
        box.setOrientation(LinearLayout.HORIZONTAL);
        box.setGravity(Gravity.CENTER_VERTICAL);
        box.setPadding(dp(context, 18), dp(context, 12), dp(context, 18), dp(context, 12));

        final NumberPicker yearPicker = picker(context);
        yearPicker.setMinValue(1900);
        yearPicker.setMaxValue(currentYear);
        yearPicker.setValue(initYear);
        final NumberPicker monthPicker = picker(context);
        monthPicker.setMinValue(1);
        monthPicker.setMaxValue(12);
        monthPicker.setValue(initMonth);
        final NumberPicker dayPicker = picker(context);
        dayPicker.setMinValue(1);
        dayPicker.setMaxValue(daysInMonth(initYear, initMonth));
        dayPicker.setValue(Math.min(initDay, dayPicker.getMaxValue()));

        addPicker(box, yearPicker, "年");
        addPicker(box, monthPicker, "月");
        addPicker(box, dayPicker, "日");

        final Runnable clampDay = () -> {
            int max = daysInMonth(yearPicker.getValue(), monthPicker.getValue());
            if (dayPicker.getMaxValue() != max) dayPicker.setMaxValue(max);
            if (dayPicker.getValue() > max) dayPicker.setValue(max);
        };
        NumberPicker.OnValueChangeListener listener = (picker, oldVal, newVal) -> clampDay.run();
        yearPicker.setOnValueChangedListener(listener);
        monthPicker.setOnValueChangedListener(listener);

        new AlertDialog.Builder(context)
                .setTitle("选择日期（年 / 月 / 日）")
                .setView(box)
                .setNegativeButton("取消", null)
                .setPositiveButton("确定", (dialog, which) -> {
                    String value = String.format(Locale.CHINA, "%04d-%02d-%02d",
                            yearPicker.getValue(), monthPicker.getValue(), dayPicker.getValue());
                    if (callback != null) callback.onPicked(value);
                })
                .show();
    }

    private static NumberPicker picker(Context context) {
        NumberPicker picker = new NumberPicker(context);
        picker.setMinValue(1);
        picker.setMaxValue(31);
        picker.setWrapSelectorWheel(false);
        picker.setDescendantFocusability(NumberPicker.FOCUS_BLOCK_DESCENDANTS);
        return picker;
    }

    private static void addPicker(LinearLayout parent, NumberPicker picker, String label) {
        LinearLayout column = new LinearLayout(parent.getContext());
        column.setOrientation(LinearLayout.VERTICAL);
        column.setGravity(Gravity.CENTER_HORIZONTAL);
        column.addView(picker, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(parent.getContext(), 180)));
        TextView labelView = new TextView(parent.getContext());
        labelView.setText(label);
        labelView.setGravity(Gravity.CENTER);
        labelView.setTextSize(12);
        column.addView(labelView);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        parent.addView(column, lp);
    }

    private static int daysInMonth(int year, int month) {
        Calendar calendar = Calendar.getInstance();
        calendar.set(year, month - 1, 1);
        return calendar.getActualMaximum(Calendar.DAY_OF_MONTH);
    }

    private static int dp(Context context, int value) {
        return Math.round(value * context.getResources().getDisplayMetrics().density);
    }
}
