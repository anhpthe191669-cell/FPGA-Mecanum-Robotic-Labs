# Lab 03 — FSM và LED 7 đoạn 74HC595

## Mục tiêu

Theo dõi FSM dịch/latch và cách xuất nhiều chữ số qua serial shift register.

## Tệp tham khảo

- `project/src/seg7_74hc595.v` — module điều khiển display.
- `project/src/robot_gamepad_v4_top.v` — display trong hệ thống hiện tại.

## Nhiệm vụ

1. Xác định các trạng thái FSM và vai trò `DIO`, `SCLK`, `RCLK`.
2. Hiển thị giá trị BCD `0`–`9` từ counter Lab 01.
3. Kiểm tra thứ tự shift/latch và digit-select trên waveform hoặc logic analyzer.
4. Phần mở rộng: hiển thị `00`–`99` hoặc mode AUTO/MANUAL. Nếu counter là binary, tự thiết kế hoặc mô tả khối binary-to-BCD; driver nhận nibble BCD và không tự đổi nhiều chữ số binary sang BCD.

## Kiểm thử tối thiểu

- Reset đưa FSM về trạng thái xác định.
- Dữ liệu được shift trước khi latch.
- Digit select theo đúng mapping board; kiểm tra active-low segment và cực tính digit theo ghi chú RTL.
- Trạng thái display ổn định, không nhảy digit sai.

## Nộp bài

Sơ đồ FSM, waveform 3 tín hiệu serial, bảng digit/BCD, ảnh display và báo cáo.

## Câu hỏi

Vì sao dữ liệu serial cần tín hiệu latch riêng? Điều gì gây ghosting hoặc thứ tự chữ số sai?
