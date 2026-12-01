# Lab 05 — PWM và driver động cơ

## Mục tiêu

Hiểu PWM 8-bit, duty threshold, lựa chọn RPWM/LPWM và ngắt enable an toàn.

## Tệp tham khảo

- `project/src/motor_4_banh_doc_lap.v` — bốn PWM output và direction mask.
- Pinout: `project/src/robot_gamepad_v4.cst`.

## Nhiệm vụ

1. Tính tần số PWM với clock 50 MHz, yêu cầu 20 kHz và bộ đếm 8-bit.
2. Mô phỏng duty 0, 64, 128, 192, 255; đo số chu kỳ mức cao trong mỗi chu kỳ PWM.
3. Kiểm tra `enable=0` làm PWM logic không kích hoạt khi `TLP_INVERT=0`.
4. Thử ban đầu với một motor qua driver, bánh kê khỏi mặt bàn, nguồn giới hạn dòng; xác nhận chiều quay và dừng rồi mới mở rộng.

## Giá trị để đối chiếu

`PWM_DIVIDER=10`, tần số tính từ RTL là `50 MHz/(10×256)=19,531.25 Hz`. Comparator là `pwm_counter < duty`, nên duty tương ứng `d/256`; giá trị 255 không phải 100%. Kết quả này là giá trị RTL tính toán; cần đo tín hiệu thực tại FPGA và đầu vào driver.

## Kiểm thử tối thiểu

- Duty 0: không có xung PWM logic.
- Duty 128: 128/256 chu kỳ ở mức hoạt động.
- `enable=0`: không kích RPWM/LPWM khi cấu hình cực tính mặc định.
- Không có hai chiều cùng kích hoạt cho một motor.
- Ghi riêng cực tính pin, reversal mask và đặc tính driver thực tế.

## Cảnh báo

Không nối motor trực tiếp FPGA. Không đổi chiều motor đang quay nếu chưa có quy trình dừng an toàn. RTL hiện chưa có acceleration ramp hay dead-time chèn khi đảo chiều; tín hiệu logic không thay thế công tắc ngắt nguồn vật lý.

## Nộp bài

Waveform và phép tính duty, ảnh đo PWM, sơ đồ dây thực tế, bảng chiều từng bánh, ảnh thử không tải và báo cáo.
