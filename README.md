# FPGA-Mecanum-Robotic-Labs

Six Verilog Labs — FPGA Mecanum Robot

Bộ bài thực hành thiết kế số bằng Verilog-2001 trên Gowin ACG525 / GW5A-25A. Sáu lab tiến dần từ clock-enable và bộ lọc đầu vào đến robot dò line, PWM bốn động cơ và điều khiển USB gamepad.

## Bắt đầu

1. Đọc [chuẩn bị và an toàn](docs/SETUP.md) trước khi cấp nguồn.
2. Mở `project/robot_gamepad_v4.gprj` bằng Gowin EDA có hỗ trợ thiết bị GW5A-25A.
3. Làm các lab theo thứ tự trong [`labs/`](labs/).
4. Mỗi lab nộp mã nguồn, waveform hoặc bằng chứng chạy board, bảng kết quả và phần giải thích theo [mẫu báo cáo](docs/REPORT_TEMPLATE.md).
5. Làm theo [hướng dẫn tạo repository và push lên GitHub](docs/GITHUB_SETUP.md) khi sẵn sàng.

## Sáu bài lab

| Lab | Chủ đề | Tệp/module tham khảo |
|---|---|---|
| [01](labs/Lab01-Counters-and-Timing/README.md) | Bộ đếm, reset và clock-enable | `project/src/clk.v` |
| [02](labs/Lab02-Synchronization-and-Filtering/README.md) | Đồng bộ đầu vào và lọc ổn định | `project/src/debound.v` |
| [03](labs/Lab03-Seven-Segment-Display/README.md) | FSM và LED 7 đoạn qua 74HC595 | `project/src/seg7_74hc595.v` |
| [04](labs/Lab04-Line-Sensor-Control/README.md) | Năm cảm biến active-low và giải mã line | `project/src/line_search.v` |
| [05](labs/Lab05-PWM-Motor-Driver/README.md) | PWM và bốn driver động cơ | `project/src/motor_4_banh_doc_lap.v` |
| [06](labs/Lab06-System-Integration/README.md) | Tích hợp AUTO/MANUAL và USB gamepad | `project/src/robot_gamepad_v4_top.v` |

## Yêu cầu phần mềm và thiết bị

- Gowin EDA hỗ trợ GW5A-25A, board ACG525 và cáp nạp tương thích.
- Verilog-2001; clock hệ thống 50 MHz.
- Để thử motor: driver BTS7960 phù hợp, nguồn motor riêng có giới hạn dòng và nối GND chung theo sơ đồ đã xác minh.
- Mô phỏng: cài một simulator Verilog (ví dụ Icarus Verilog hoặc simulator của Gowin); xem từng lab để biết testbench gợi ý.

## An toàn và giới hạn hiện tại

- Không nối động cơ trực tiếp vào FPGA. Thử motor ban đầu khi bánh được kê khỏi mặt bàn.
- Kiểm tra pinout trong `project/src/robot_gamepad_v4.cst`; không hot-plug dây khi đang cấp nguồn.
- Ở AUTO, mất line sẽ tiếp tục tìm line; BACK chỉ dừng MANUAL. Đây không phải hệ thống dừng khẩn cấp; cần công tắc/ngắt nguồn motor vật lý.
- Rút receiver USB khi MANUAL được kiểm tra riêng; mất kết nối radio giữa tay cầm và receiver chưa được bảo đảm phát hiện bởi RTL hiện tại.
- USB qua GPIO là giao diện thử nghiệm, không phải tuyên bố tuân thủ chứng nhận USB.

## Cấu trúc

```text
docs/       hướng dẫn chung, an toàn, mẫu báo cáo
labs/       sáu lab độc lập, có mục tiêu và checklist
project/    project Gowin và RTL nền của robot v4
```

## Tiến độ

Tài liệu hướng dẫn đã được tạo từ `LAB_THUC_HANH_FPGA.md` và đối chiếu với mã nguồn v4. Chưa kèm kết quả mô phỏng/đo phần cứng; các bài tập yêu cầu sinh viên bổ sung và ghi lại bằng chứng thực tế. Chọn và thêm giấy phép (license) trước khi công khai mã nguồn hoặc tài liệu mà bạn không sở hữu quyền phát hành.

## Gợi ý chấm điểm

- Thiết kế đúng yêu cầu, build/mô phỏng được: 40%
- Kiểm thử đủ ca và kết quả kiểm chứng được: 30%
- Giải thích nguyên lý và trả lời câu hỏi: 20%
- Trình bày mã và báo cáo: 10%

## Ngôn ngữ

README chung và hướng dẫn lab viết bằng tiếng Việt; tên module, tín hiệu và công cụ giữ nguyên theo mã nguồn.
