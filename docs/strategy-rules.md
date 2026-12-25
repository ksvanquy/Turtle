# Luật chiến lược

Tài liệu này mô tả hành vi hiện tại của implementation; không thay thế quy định quản trị rủi ro ngoài repo.

## Hai hệ thống

| Tham số | System 1 | System 2 |
|---|---:|---:|
| Entry High/Low | 20 nến | 55 nến |
| Exit High/Low | 10 nến | 20 nến |
| Failsafe 55 nến | Có | Không |

Các kênh loại trừ nến hiện tại. Tín hiệu breakout mua xảy ra trên mức cao; breakout bán xảy ra trên mức thấp.

## N

N là 20-period Wilder average của True Range:

```text
True Range = max(high, close_n-1) - min(low, close_n-1)
N = average(True Range, 20)
```

Trước khi đủ 20 nến, N không có giá trị.

## Entry

- Breakout mua: giá > Entry High; giá mô phỏng ít nhất tick phía trên mức kênh.
- Breakout bán: giá < Entry Low; giá mô phỏng ít nhất tick phía dưới mức kênh.
- System 1 có bộ lọc virtual:
  - breakout virtual trước đó thắng thì breakout 20 nến kế tiếp bị bỏ qua;
  - breakout trước đó thua thì breakout 20 nến kế tiếp được nhận;
  - breakout 20 nến bị bỏ qua vẫn có thể tạo tín hiệu Failsafe 55.
- Khi một nến có cả breakout mua và bán theo OHLC, entry không được giả định thứ tự.
- Khi Entry, Add, Stop hoặc Exit giao nhau trong cùng M1, thứ tự chỉ được ghi
  nếu có evidence verified. OHLC-only không được dùng để chọn một sequence
  ngầm. Chính sách và evidence tuân theo
  [Execution Semantics Blueprint](../blueprints/execution-semantics-blueprint.md).

## Unit và Add

- Tối đa 4 Unit.
- Unit đầu khớp tại breakout có điều chỉnh tick.
- Unit mới được thêm sau mỗi `0.5N` theo hướng vị thế.
- Mức Add lấy theo giá khớp gần nhất.
- Khi Unit mới khớp, mọi stop hiện có dịch `0.5N` theo hướng vị thế.
- Không thêm Unit vượt mức 4.

## Stop và Exit

- Stop ban đầu mỗi Unit cách Entry `2N`.
- Khi stop chạm, Unit giảm dần; stop một phần không đóng toàn bộ vị thế nếu còn Unit.
- Stop hiện tại cho Hedge mode quản lý từng Unit.
- Netting mode dùng một SL server-side bảo thủ nhất ở trạng thái stop hiện tại.
- System 1 thoát bằng kênh 10 nến.
- System 2 thoát bằng kênh 20 nến.
- Không có Take Profit cố định.
- Nếu bật reversal và thoát toàn bộ, hệ thống có thể nhận entry ngược chiều trong cùng nến hoặc cùng chu kỳ live.

## Quy tắc sizing

Theo Turtle gốc, khối lượng tham chiếu được tính bằng equity, `InpRiskPercent`, khoảng stop `2N` và tick specs:

```text
lots = equity * risk_percent / 100 / (2N / tick_size * tick_value_loss)
lots = floor(lots / volume_step) * volume_step
lots = clamp(lots, volume_min, volume_max)
```

`InpRiskPercent` được định nghĩa là phần trăm equity rủi ro tối đa tại stop ban đầu `2N` cho mỗi Unit. Chi phí giao dịch và trượt giá có thể làm lỗ thực tế cao hơn mức lý thuyết.
