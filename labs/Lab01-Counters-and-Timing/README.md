# Lab 01 — Bộ đếm và nhịp thời gian

## Mục tiêu

Hiểu clock hệ thống 50 MHz, reset đồng bộ/bất đồng bộ theo thiết kế, bộ đếm và xung `clock-enable` rộng đúng một chu kỳ.

## Tệp tham khảo

- `project/src/clk.v` — module `clk_tick_gen`.
- `project/src/robot_gamepad_v4_top.v` — cách dùng tick để cập nhật line controller.

## Nhiệm vụ

1. Đọc module `clk_tick_gen`; giải thích `DIVIDER` và vì sao `tick_5k` là clock-enable chứ không phải clock mới.
2. Tạo testbench với tham số nhỏ để kiểm tra reset, chu kỳ tick và độ rộng một chu kỳ.
3. Tạo bộ đếm thập phân 0–9, cập nhật đúng một lần trên mỗi tick.
4. Nạp board và nối LED theo pin constraint đã kiểm tra. Nếu tick chậm khó quan sát, tạm chỉnh tham số trong bản lab, không đổi clock vật lý.

## Kiểm thử tối thiểu

- Reset giữ counter ở trạng thái khởi đầu.
- Tick xuất hiện sau đúng số chu kỳ divider quy định.
- Tick không giữ mức 1 nhiều chu kỳ liên tục.
- Counter chạy `0,1,...,9,0` và không tăng ở chu kỳ không có tick.

## Nộp bài

RTL, testbench, waveform có `clk/rst_n/tick/counter`, ảnh LED và báo cáo theo `docs/REPORT_TEMPLATE.md`.

## Câu hỏi

Vì sao dùng clock-enable thường an toàn/dễ kiểm soát hơn việc tạo clock bằng logic tổ hợp?
