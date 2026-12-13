package com.lingdong.kangyang.voice;

import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.recyclerview.widget.RecyclerView;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;

/** 问询列表适配器（原生 RecyclerView：用户/AI/图表三种 ViewType）。 */
public class ChatAdapter extends RecyclerView.Adapter<RecyclerView.ViewHolder> {
    public static final int TYPE_AI = 0;
    public static final int TYPE_USER = 1;
    /** 问询内嵌趋势图（如历史心率折线图）。 */
    public static final int TYPE_CHART = 2;

    public interface OnQuoteListener {
        void onQuote(String text);
    }

    public static class Message {
        public final int type;
        public String text;
        public String time;
        public boolean thinking;
        public float[] chartValues;
        public String[] chartLabels;
        public String chartNote;

        public Message(int type, String text) {
            this(type, text, false);
        }

        public Message(int type, String text, boolean thinking) {
            this.type = type;
            this.text = text;
            this.thinking = thinking;
            this.time = new SimpleDateFormat("MM-dd HH:mm", Locale.CHINA).format(new Date());
        }

        public Message(int type, String text, String time) {
            this.type = type;
            this.text = text;
            this.time = time;
        }

        public static Message chart(String title, String note) {
            Message message = new Message(TYPE_CHART, title);
            message.chartNote = note;
            return message;
        }
    }

    private final List<Message> data = new ArrayList<>();
    /** AI 思考中统一提示：爱马仕橙「正在思考」+ 3 个点 ValueAnimator 循环跳动（task-25）。 */
    private ThinkingDots thinkingDots;
    private TextView thinkingView;
    private OnQuoteListener quoteListener;

    public void setOnQuoteListener(OnQuoteListener listener) {
        this.quoteListener = listener;
    }

    public void add(Message message) {
        data.add(message);
        notifyItemInserted(data.size() - 1);
    }

    public void clear() {
        stopThinking();
        data.clear();
        notifyDataSetChanged();
    }

    public void addAll(java.util.List<Message> messages) {
        data.addAll(messages);
        notifyDataSetChanged();
    }

    public void updateLast(String text) {
        if (data.isEmpty()) return;
        Message last = data.get(data.size() - 1);
        last.thinking = false;
        last.text = text;
        stopThinking();
        notifyItemChanged(data.size() - 1);
    }

    /** 成员年龄/性别异步读取后，原位替换问询称呼，不新增气泡。 */
    public void updateAt(int position, String text) {
        if (position < 0 || position >= data.size()) return;
        Message item = data.get(position);
        item.thinking = false;
        item.text = text;
        notifyItemChanged(position);
    }

    /** 趋势图异步数据回来后原位更新，不新增气泡、不打断 AI 流式回答。 */
    public void updateChart(int position, float[] values, String[] labels, String note) {
        if (position < 0 || position >= data.size()) return;
        Message item = data.get(position);
        if (item.type != TYPE_CHART) return;
        item.chartValues = values;
        item.chartLabels = labels;
        item.chartNote = note;
        notifyItemChanged(position);
    }

    public int lastIndex() {
        return data.size() - 1;
    }

    @Override
    public int getItemViewType(int position) {
        return data.get(position).type;
    }

    @NonNull
    @Override
    public RecyclerView.ViewHolder onCreateViewHolder(@NonNull ViewGroup parent, int viewType) {
        if (viewType == TYPE_CHART) {
            View view = LayoutInflater.from(parent.getContext())
                    .inflate(R.layout.item_message_chart, parent, false);
            return new ChartHolder(view);
        }
        int layout = viewType == TYPE_USER ? R.layout.item_message_user : R.layout.item_message_ai;
        View view = LayoutInflater.from(parent.getContext()).inflate(layout, parent, false);
        return new MessageHolder(view);
    }

    @Override
    public void onBindViewHolder(@NonNull RecyclerView.ViewHolder holder, int position) {
        Message item = data.get(position);
        if (item.type == TYPE_CHART) {
            bindChart((ChartHolder) holder, item);
            return;
        }
        MessageHolder messageHolder = (MessageHolder) holder;
        TextView text = messageHolder.text;
        messageHolder.time.setText(item.time == null ? "" : item.time);
        text.setOnLongClickListener(v -> {
            showMessageActions(text.getContext(), sanitizeForDisplay(item.text));
            return true;
        });
        if (item.thinking) {
            startThinking(text);
        } else {
            // 只有「思考中」那条消息自己的 View 才需要停掉动画，避免顺手清掉别的行的进度。
            if (thinkingView != text) stopThinking();
            text.setText(sanitizeForDisplay(item.text));
        }
    }

    private void showMessageActions(Context context, String text) {
        if (text == null || text.trim().isEmpty()) return;
        new AlertDialog.Builder(context)
                .setItems(new String[]{"复制", "引用"}, (dialog, which) -> {
                    if (which == 0) {
                        ClipboardManager clipboard =
                                (ClipboardManager) context.getSystemService(Context.CLIPBOARD_SERVICE);
                        if (clipboard != null) {
                            clipboard.setPrimaryClip(ClipData.newPlainText("康养问询", text));
                            Toast.makeText(context, "已复制", Toast.LENGTH_SHORT).show();
                        }
                    } else if (quoteListener != null) {
                        quoteListener.onQuote(text);
                    }
                })
                .show();
    }

    private void bindChart(ChartHolder holder, Message item) {
        holder.title.setText(sanitizeForDisplay(item.text));
        float[] values = item.chartValues == null ? new float[0] : item.chartValues;
        if (values.length > 0) {
            float min = values[0];
            float max = values[0];
            for (float value : values) {
                min = Math.min(min, value);
                max = Math.max(max, value);
            }
            holder.chart.setLineData(values, item.chartLabels, "", Math.max(0f, min - 5f), max + 5f);
        } else {
            holder.chart.setLineData(new float[0], null, "", 0f, 1f);
        }
        holder.note.setText(item.chartNote == null ? "" : item.chartNote);
    }

    /**
     * task-94 P0 兜底：历史会话里可能把「用户原话 + 内部系统提示词」整段落库
     * （后端 2026-11-30 已改为只存 display_query）。渲染时再剥离一次，
     * 避免老人看到「【语音畅聊模式】你是…禁止 Markdown…」这类内部指令。
     */
    public static String sanitizeForDisplay(String text) {
        if (text == null || text.isEmpty()) return text;
        // 2026-11-30 V2.0：统一交 DisplayText 清洗（null/JSON/内部提示词），命中内部指令整条隐藏。
        // 2026-12-11：长回答按段落空行排版，避免整段推理挤在一起。
        return DisplayText.paragraphs(DisplayText.clean(text));
    }

    @Override
    public void onViewRecycled(@NonNull RecyclerView.ViewHolder holder) {
        super.onViewRecycled(holder);
        stopThinking();
    }

    @Override
    public void onDetachedFromRecyclerView(@NonNull RecyclerView recyclerView) {
        super.onDetachedFromRecyclerView(recyclerView);
        stopThinking();
    }

    private void startThinking(TextView view) {
        stopThinking();
        thinkingView = view;
        thinkingDots = ThinkingDots.start(view,
                view.getContext().getString(R.string.lk_chat_thinking));
    }

    private void stopThinking() {
        if (thinkingDots != null) {
            thinkingDots.stop();
            thinkingDots = null;
        }
        thinkingView = null;
    }

    @Override
    public int getItemCount() {
        return data.size();
    }

    static class MessageHolder extends RecyclerView.ViewHolder {
        final TextView text;
        final TextView time;

        MessageHolder(@NonNull View itemView) {
            super(itemView);
            text = itemView.findViewById(R.id.tvMessage);
            time = itemView.findViewById(R.id.tvMessageTime);
        }
    }

    static class ChartHolder extends RecyclerView.ViewHolder {
        final TextView title;
        final MetricChartView chart;
        final TextView note;

        ChartHolder(@NonNull View itemView) {
            super(itemView);
            title = itemView.findViewById(R.id.tvChartTitle);
            chart = itemView.findViewById(R.id.chartMessage);
            note = itemView.findViewById(R.id.tvChartNote);
        }
    }
}
