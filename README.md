# Turtle Trading System - MetaTrader 5

`Turtle.mq5` là indicator mô phỏng chiến lược Turtle Trading trên MetaTrader 5. Phiên bản hiện tại: **1.80**.

Indicator tính trạng thái mô phỏng, hiển thị kênh breakout, Unit, mức stop, nhãn và cảnh báo. Indicator **không mở, sửa hoặc đóng lệnh giao dịch thực**.

## Nội dung

- [Hai chế độ hệ thống](#hai-chế-độ-hệ-thống)
- [N và 1 Unit](#n-và-1-unit)
- [Luật giao dịch mô phỏng](#luật-giao-dịch-mô-phỏng)
- [Tham số đầu vào](#tham-số-đầu-vào)
- [Buffer và đường trên biểu đồ](#buffer-và-đường-trên-biểu-đồ)
- [Nhãn và cảnh báo](#nhãn-và-cảnh-báo)
- [Cài đặt và sử dụng](#cài-đặt-và-sử-dụng)
- [Lưu ý](#lưu-ý)

## Hai chế độ hệ thống

| Tham số | System 1 | System 2 |
|---|---:|---:|
| Kênh vào | 20 nến | 55 nến |
| Kênh thoát | 10 nến | 20 nến |
| Failsafe 55 nến | Có | Không |

- **System 1:** nhận breakout 20 nến, trừ trường hợp bộ lọc virtual xác định breakout gần nhất là thắng.
- **Failsafe 55:** khi breakout 20 nến bị bỏ qua, indicator kiểm tra thêm breakout 55 nến. Tín hiệu vào này được đánh dấu `FS55`.
- **System 2:** nhận breakout 55 nến và thoát theo kênh 20 nến.

Luật gốc Turtle được thiết kế chủ yếu cho khung ngày. Khi chạy khung khác `D1`, indicator vẫn tính trạng thái nhưng hiển thị cảnh báo: `Luật gốc dùng khung D1`.

## N và 1 Unit

`N` là true range trung bình động 20 nến:

```text
true range = max(high, close_n-1) - min(low, close_n-1)
N = average(true range, 20)
```

Khối lượng tham chiếu cho 1 Unit được tính từ equity, phần trăm rủi ro và thông số lot của symbol:

```text
lots = equity * InpRiskPercent / 100 / (N / tick_size * tick_value_loss)
lots = floor(lots / volume_step) * volume_step
lots = clamp(lots, volume_min, volume_max)
```

Nếu symbol không có dữ liệu tick hoặc volume hợp lệ, khối lượng hiển thị là `0.00 lot`. Giá trị này chỉ để tham khảo; indicator không đặt lệnh và không quản lý tài khoản thực.

## Luật giao dịch mô phỏng

### Vào lệnh

- Giá trên đỉnh breakout: mở vị thế mua mô phỏng.
- Giá dưới đáy breakout: mở vị thế bán mô phỏng.
- Giá breakout mua/sell được điều chỉnh ít nhất thêm một tick so với kênh.

#### Bộ lọc System 1

System 1 duy trì một lệnh virtual đơn giản để theo dõi breakout 20 nến gần nhất:

- Lệnh virtual thoát khi chạm stop ban đầu `2N` hoặc thoát kênh 10 nến.
- Nếu breakout đóng với lợi nhuận, breakout 20 nến kế tiếp bị bỏ qua.
- Nếu breakout đóng thua, breakout 20 nến kế tiếp được nhận.
- Khi breakout 20 nến bị bỏ qua, indicator vẫn kiểm tra breakout 55 nến.
- Với `InpStrictEntryBar=true`, râu nến vào chạm stop ngay `2N` được xem là lệnh virtual thua.

Lệnh virtual không nhồi Unit và không phải lệnh giao dịch thật.

### Nhồi lệnh

- Tối đa 4 Unit.
- Unit mới được nhồi khi giá theo hướng vị thế thêm `0.5N` so với mức nhồi trước.
- Khi thêm Unit, toàn bộ stop hiện có dời theo hướng lệnh `0.5N`.
- Khi có đủ 4 Unit, indicator không thêm nữa.
- Nhãn nhồi chỉ được vẽ khi `InpShowAddLabels=true`.

### Stop và thoát

- Stop ban đầu cách giá vào **2N**.
- Nếu râu nến chạm stop, các Unit có thể giảm dần; nhãn `STOP 2N`/`STOP 2N -> nU` cho biết số Unit còn lại.
- System 1 thoát bằng kênh 10 nến; System 2 dùng kênh 20 nến.
- Nhãn thoát tương ứng là `EXIT 10D` hoặc `EXIT 20D`.
- Nếu nến thoát toàn bộ vị thế, `InpAllowSameBarReversal=true` cho phép vào đảo chiều ngay trên cùng nến.

## Tham số đầu vào

| Input | Mặc định | Mô tả |
|---|---:|---|
| `InpSystem` | `SYSTEM_1` | Chọn System 1 (20/10) hoặc System 2 (55/20). |
| `InpRiskPercent` | `1.0` | Phần trăm equity dùng để tính khối lượng tham chiếu cho 1 Unit. |
| `InpAlerts` | `true` | Gửi `Alert` khi tổ hợp trạng thái và số Unit thay đổi. |
| `InpShowLabels` | `true` | Hiển thị nhãn vào, nhồi, stop, thoát và nhãn live. |
| `InpShowAddLabels` | `true` | Hiển thị nhãn nhồi Unit 2U-4U. |
| `InpAllowSameBarReversal` | `true` | Cho phép đảo chiều ngay trên nến thoát toàn bộ vị thế. |
| `InpLabelLookback` | `300` | Số nến gần nhất gắn nhãn lịch sử; `0` hiển thị toàn bộ. |
| `InpStrictEntryBar` | `true` | Râu nến vào/nhồi chạm stop được xét là stop. |
| `InpFontSize` | `8` | Cỡ chữ nhãn, giới hạn trong code từ 7 đến 12. |
| `InpLabelGapPx` | `6` | Khoảng cách tối thiểu giữa nhãn và marker/nhãn khác. |

## Buffer và đường trên biểu đồ

Indicator có 11 buffer và 11 plot:

| Buffer | Plot | Ý nghĩa |
|---|---|---|
| 0 | Entry High | Đỉnh breakout theo System đang chọn |
| 1 | Entry Low | Đáy breakout theo System đang chọn |
| 2 | Exit High | Kênh thoát cho vị thế bán |
| 3 | Exit Low | Kênh thoát cho vị thế mua |
| 4 | Stop 2N | Mức stop của Unit cuối cùng |
| 5 | Buy | Marker vào mua |
| 6 | Sell | Marker vào bán |
| 7 | Add Buy | Marker nhồi Unit mua |
| 8 | Add Sell | Marker nhồi Unit bán |
| 9 | Exit/Stop | Marker thoát kênh hoặc stop |
| 10 | N | Buffer biến động trung bình N |

Plot `N` dùng `DRAW_NONE`, vì vậy không hiển thị riêng trên biểu đồ.

## Nhãn và cảnh báo

### Nhãn Turtle

- `LONG nU` / `SHORT nU`: vị thế mô phỏng đang giữ `n` Unit.
- `FS55 LONG nU` / `FS55 SHORT nU`: vị thế mở bằng tín hiệu Failsafe 55.
- `STOP 2N`: toàn bộ vị thế bị stop hoặc nhãn tổng hợp của lần stop cuối.
- `STOP 2N -> nU`: stop một phần, còn `n` Unit.
- `EXIT 10D` / `EXIT 20D`: thoát theo kênh tương ứng.

Nhãn được bố trí bên trái marker và tự đẩy sang trái nếu xảy ra đụng nhau. Khi thay đổi kích thước biểu đồ hoặc scale, indicator bố trí lại nhãn qua `CHARTEVENT_CHART_CHANGE`.

### Comment và cảnh báo

Góc trái trên biểu đồ hiển thị:

```text
Turtle Sx | LONG/SHORT/FLAT n Unit | N=... | 1 Unit=... lot | Lbl=...
STOP=...  (khi đang có vị thế)
Lưu ý: luật gốc dùng khung D1  (khi không dùng D1)
```

Với `InpAlerts=true`, indicator gửi một cảnh báo trên thanh thay đổi trạng thái vị thế hoặc số Unit. Cảnh báo không được lặp lại trong cùng nến hiện tại.

## Cài đặt và sử dụng

1. Copy `Turtle.mq5` vào thư mục:

   ```text
   MT5 Data Folder\MQL5\Indicators\
   ```

2. Mở MetaEditor 5, compile `Turtle.mq5`.
3. Kéo indicator ra biểu đồ một symbol và khung thời gian mong muốn.
4. Chọn `InpSystem`, `InpRiskPercent` và các tùy chọn hiển thị.
5. Xem kênh, marker, nhãn và dòng trạng thái trực tiếp trên biểu đồ.

## Lưu ý

- Indicator là mô phỏng; không tự đặt lệnh, không có take profit và không tự quản lý rủi ro tài khoản.
- Trạng thái nến hiện tại được tính bằng bản sao live, có thể thay đổi trước khi nến đóng.
- Khi có dữ liệu mới, indicator xử lý lại các nến lịch sử chưa tính và giữ trạng thái mô phỏng trong phiên.
- Lệnh virtual của System 1 chỉ dùng để lọc breakout 20 nến; không bao gồm nhồi Unit và không phản ánh đầy đủ rủi ro thực.
- Trước khi dùng làm tín hiệu giao dịch, nên kiểm tra hành vi trên dữ liệu lịch sử của symbol, khung thời gian và broker cụ thể.
#   T u r t l e T r a d i n g S y s t e m  
 