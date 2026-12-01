# Lab 04 — Cảm biến line và giải mã hướng

## Mục tiêu

Kết hợp cảm biến IR 5 kênh active-low với lọc đầu vào và bộ điều khiển quy tắc ưu tiên.

## Tệp tham khảo

- `project/src/debound.v` — đồng bộ/lọc.
- `project/src/line_search.v` — `line_seen = ~sensor_out` và priority rules.

## Nhiệm vụ

1. Xác định bit 0 là cảm biến ngoài cùng trái, bit 4 ngoài cùng phải; ghi bảng cực tính cảm biến.
2. Tạo testbench chạy toàn bộ 32 mẫu `line_seen[4:0]`.
3. Kiểm tra các điều kiện ưu tiên từ trên xuống: all-on marker, all-off line-loss, cảm biến biên, cảm biến trong, center, fallback.
4. Quan sát `search_left` được ghi nhớ qua điều kiện trái/phải.
5. Nối cảm biến thật chỉ sau khi xác nhận mức logic và nguồn phù hợp.

## Kiểm thử tối thiểu

| `line_seen` | Kết quả mong đợi |
|---|---|
| `11111` | `forward` (marker; tiếp tục đi qua) |
| `00000` | `search` theo hướng được nhớ |
| `10000` | `turn_left_strong` |
| `00001` | `turn_right_strong` |
| `00100` | `forward` |

Trong mỗi update, tối đa một trong sáu lệnh `forward/turn_left/turn_left_strong/turn_right/turn_right_strong/search` bật. Mất line dẫn đến tiếp tục tìm line, không có timeout dừng trong RTL hiện tại.

## Nộp bài

Testbench 32 mẫu, bảng kết quả lệnh one-hot, waveform và ảnh cảm biến/LED thực.

## Câu hỏi

Tại sao thứ tự priority làm thay đổi quyết định khi nhiều cảm biến cùng thấy line?
