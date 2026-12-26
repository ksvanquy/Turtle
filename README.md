# Turtle Indicator for MetaTrader 5

Repo này chỉ giữ Indicator Turtle. Indicator mô phỏng trạng thái Turtle,
hiển thị kênh breakout, N, Unit, stop và tín hiệu, nhưng không mở hoặc quản lý
lệnh giao dịch thực.

## Cấu trúc

```text
Include/Turtle/
  Domain/
  Market/
  Replay/
  Adapter/
  Risk/
Indicators/Turtle/Turtle.mq5
Tests/
docs/
```

## Chạy Indicator

1. Sao chép thư mục `Include/Turtle` vào thư mục `MQL5\Include\Turtle`.
2. Sao chép `Indicators\Turtle\Turtle.mq5` vào `MQL5\Indicators\Turtle`.
3. Compile và kéo Indicator lên chart.
4. Luật gốc Turtle được thiết kế cho khung D1.

## Tham số chính

- `InpSystem`: chọn SYSTEM_1 hoặc SYSTEM_2.
- `InpRiskPercent`: tính khối lượng tham chiếu cho 1 Unit.
- `InpAlerts`, `InpShowLabels`, `InpShowAddLabels`: điều khiển cảnh báo và nhãn.
- `InpLabelLookback`: giới hạn số nến lịch sử dùng để vẽ nhãn; `0` hiển thị toàn bộ.
Indicator chỉ chạy replay OHLC-only. Các tín hiệu và fill thứ tự không được
xác nhận từ dữ liệu nến. Trên một nến có nhiều mức giá được chạm, trình tự
thực tế có thể khác mô phỏng.

## Kiểm thử

Các script trong `Tests\Unit` và `Tests\Scenarios` kiểm thử module và replay
liên quan đến Indicator. Compile từng script trong MetaEditor và chạy từ Navigator.
