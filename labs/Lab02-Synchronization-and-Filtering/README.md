# Lab 02 — Đồng bộ đầu vào và lọc ổn định

## Mục tiêu

Đưa đầu vào bất đồng bộ vào miền clock 50 MHz và loại bỏ các thay đổi ngắn hơn ngưỡng ổn định.

## Tệp tham khảo

- `project/src/debound.v` — `sensor_filter`, bộ lọc 5 kênh active-low.

## Nhiệm vụ

1. Vẽ đường đi `sensor_in -> sync1 -> sync2 -> candidate -> sensor_out`.
2. Mô phỏng một xung nhiễu ngắn hơn `FILTER_CYCLES`, một lần chuyển ổn định, và nhiễu lặp.
3. Đo độ trễ theo chu kỳ clock cho tham số mô phỏng nhỏ; tính giá trị xấp xỉ ở 50 MHz cho `FILTER_CYCLES=2,500`.
4. Phần mở rộng: viết bộ lọc riêng cho KEY có tạo sự kiện nhấn một lần. Không giả định module lọc cảm biến hiện tại đã tạo pulse/debounce cho nút.

## Kiểm thử tối thiểu

- Reset khởi tạo đầu vào active-low ở mức “không thấy line”.
- Thay đổi ngắn không cập nhật đầu ra lọc.
- Thay đổi ổn định đủ chu kỳ được chấp nhận.
- Kiểm tra `ready` là bộ đếm startup cố định, không phải báo cáo liên tục về độ ổn định mọi đầu vào.

## Nộp bài

Testbench/waveform cho xung nhiễu và chuyển ổn định, giải thích số chu kỳ trễ và câu trả lời báo cáo.

## Câu hỏi

Hai tầng FF và bộ đếm ổn định giải quyết hai vấn đề nào khác nhau? Vì sao mô phỏng không chứng minh loại bỏ hoàn toàn metastability?
