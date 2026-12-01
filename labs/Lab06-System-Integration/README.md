# Lab 06 — Tích hợp AUTO/MANUAL và USB gamepad

## Mục tiêu

Tích hợp line sensors, line-search, USB host, lựa chọn mode và bốn động cơ Mecanum.

## Tệp tham khảo

- `project/src/robot_gamepad_v4_top.v`
- `project/src/gamepad_mode_control.v`
- `project/src/pad_decode.v`, `usb_input_core.v`, `usb_host.v`, `usb_phy.v`
- `project/src/line_search.v`, `motor_4_banh_doc_lap.v`

## Nhiệm vụ

1. Build project nền, xác nhận pin/clock, sau đó nạp board.
2. Kiểm tra AUTO: mặc định AUTO sau reset; thử line giữa/trái/phải, marker và mất line.
3. Nhấn KEY2 để chọn MANUAL; kiểm tra đủ tám hướng, neutral, BACK; KEY1 chọn AUTO. Nếu nhấn đồng thời, AUTO có ưu tiên.
4. Ghi lại wheel order M1 trước-phải, M2 trước-trái, M3 sau-phải, M4 sau-trái và xác nhận mecanum X.
5. Kiểm tra USB receiver removal ở MANUAL theo checklist an toàn; tuyệt đối không xem đây là emergency stop.

## Bảng kịch bản tối thiểu

| Mode | Kịch bản | Kết quả theo RTL cần kiểm tra |
|---|---|---|
| AUTO | Line giữa/trái/phải | Lệnh tiến/rẽ tương ứng với bảng priority |
| AUTO | Không cảm biến thấy line | Tiếp tục search theo hướng nhớ; không tự dừng |
| AUTO | Nhấn BACK hoặc tháo USB | AUTO không bị BACK/USB khóa; dùng ngắt nguồn khi cần dừng |
| MANUAL | Không có hướng | `manual_vector_valid=0`, bốn duty bằng 0 |
| MANUAL | Tiến/lùi/ngang/chéo | Đúng tổ hợp bánh sau khi áp dụng reversal mask |
| MANUAL | BACK / `configured` mất | Manual drive bị khóa sau đồng bộ về 50 MHz |
| Mode keys | KEY1 và KEY2 cùng nhấn | AUTO ưu tiên |

Lưu ý: RTL sử dụng USB `configured` để tạo `controller_ready`; trạng thái `pad_link` và độ mới của report không được dùng để khóa motor. Mất sóng tay cầm trong khi receiver còn cắm có thể không được nhận biết.

## Nộp bài

Log build và phiên bản tool, sơ đồ khối, bảng ca thử có PASS/FAIL, ảnh/video board, lỗi mapping thực tế và cách khắc phục, cùng báo cáo tổng kết.

## Câu hỏi

Những tín hiệu nào đi qua clock domain crossing? Vì sao đồng bộ từng bit hai tầng chưa bảo đảm một từ nhiều bit được chụp đồng nhất?
