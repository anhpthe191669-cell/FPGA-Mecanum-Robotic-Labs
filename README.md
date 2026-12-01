# FPGA-Mecanum-Robotic-Labs

**Bộ 6 bài thực hành thiết kế số với Verilog trên robot Mecanum dò line.**

Repository dành cho việc học và thực hành trên board **Gowin ACG525 / GW5A-25A**, sử dụng **Verilog-2001**. Các bài học đi từ bộ đếm, đồng bộ tín hiệu và hiển thị đến xử lý cảm biến dò line, điều khiển bốn động cơ và tích hợp tay cầm USB.

## Danh sách bài thực hành

Mở liên kết của từng lab để xem mục tiêu, nhiệm vụ, các trường hợp kiểm thử và yêu cầu nộp bài. Nên thực hiện theo thứ tự từ Lab 01 đến Lab 06.

| Bài thực hành | Nội dung chính | Mã nguồn tham khảo |
|---|---|---|
| [Lab 01 — Bộ đếm và nhịp thời gian](labs/Lab01-Counters-and-Timing/README.md) | Reset, clock-enable và bộ đếm thập phân 0–9 | [`clk.v`](project/src/clk.v) |
| [Lab 02 — Đồng bộ đầu vào và lọc ổn định](labs/Lab02-Synchronization-and-Filtering/README.md) | Đồng bộ tín hiệu cảm biến, lọc xung nhiễu và đo độ trễ | [`debound.v`](project/src/debound.v) |
| [Lab 03 — FSM và LED 7 đoạn](labs/Lab03-Seven-Segment-Display/README.md) | Hiển thị BCD, dịch dữ liệu và chốt đầu ra qua 74HC595 | [`seg7_74hc595.v`](project/src/seg7_74hc595.v) |
| [Lab 04 — Cảm biến line và giải mã hướng](labs/Lab04-Line-Sensor-Control/README.md) | Năm cảm biến active-low, 32 mẫu đầu vào và xử lý mất line | [`line_search.v`](project/src/line_search.v) |
| [Lab 05 — PWM và driver động cơ](labs/Lab05-PWM-Motor-Driver/README.md) | Duty cycle, tín hiệu chiều quay và kiểm thử bốn kênh động cơ | [`motor_4_banh_doc_lap.v`](project/src/motor_4_banh_doc_lap.v) |
| [Lab 06 — Tích hợp hệ thống](labs/Lab06-System-Integration/README.md) | Chế độ AUTO/MANUAL, dò line và điều khiển bằng USB gamepad | [`robot_gamepad_v4_top.v`](project/src/robot_gamepad_v4_top.v) |

## Cấu trúc repository

```text
FPGA-Mecanum-Robotic-Labs/
├── README.md
├── CONTRIBUTING.md
├── docs/
│   ├── SETUP.md                         # Chuẩn bị, build và an toàn
│   ├── REPORT_TEMPLATE.md               # Mẫu báo cáo thực hành
│   └── GITHUB_SETUP.md                  # Hướng dẫn sử dụng Git/GitHub
├── labs/
│   ├── Lab01-Counters-and-Timing/
│   ├── Lab02-Synchronization-and-Filtering/
│   ├── Lab03-Seven-Segment-Display/
│   ├── Lab04-Line-Sensor-Control/
│   ├── Lab05-PWM-Motor-Driver/
│   └── Lab06-System-Integration/
└── project/
    ├── README.md                        # Thông tin project nền
    ├── UPSTREAM.md                      # Nguồn và quyền sử dụng
    ├── robot_gamepad_v4.gprj             # Project Gowin
    ├── build.tcl                        # Script build
    └── src/                             # RTL và tệp ràng buộc chân/timing
```

Mỗi thư mục trong `labs/` có một README hướng dẫn riêng. Các lab sử dụng chung mã nguồn nền trong [`project/src/`](project/src/); người học tạo testbench và chỉnh sửa các module theo yêu cầu của từng bài.

## Yêu cầu phần mềm và thiết bị

- **Phần mềm:** Gowin EDA có hỗ trợ GW5A-25A và một công cụ mô phỏng Verilog tương thích, chẳng hạn Icarus Verilog hoặc simulator của Gowin.
- **Board:** ACG525, thiết bị `GW5A-LV25UG324C2/I1`, clock hệ thống 50 MHz và cáp nạp tương thích.
- **Ngoại vi:** LED 7 đoạn qua 74HC595, năm cảm biến dò line và USB gamepad/receiver cho các bài tương ứng.
- **Động cơ:** bốn động cơ cho robot Mecanum, driver BTS7960 phù hợp và nguồn động cơ riêng có giới hạn dòng; nối GND chung theo sơ đồ đã xác minh.

Xem [hướng dẫn chuẩn bị môi trường và an toàn](docs/SETUP.md) để kiểm tra kết nối, pinout và quy trình build trước khi thử phần cứng.

## Bắt đầu thực hành

Tải repository bằng **Code → Download ZIP** trên GitHub và giải nén, hoặc dùng Git:

```bash
git clone https://github.com/anhpthe191669-cell/FPGA-Mecanum-Robotic-Labs.git
cd FPGA-Mecanum-Robotic-Labs
```

Repository Private yêu cầu tài khoản có quyền truy cập khi tải hoặc clone.

1. Đọc [`docs/SETUP.md`](docs/SETUP.md) và chuẩn bị phần mềm, board, ngoại vi cần dùng.
2. Mở [`project/robot_gamepad_v4.gprj`](project/robot_gamepad_v4.gprj) bằng Gowin EDA; kiểm tra device và top module `robot_gamepad_v4_top`.
3. Build project nền để kiểm tra môi trường trước khi chỉnh sửa. Chỉ nạp board sau khi build thành công và xác nhận pinout.
4. Bắt đầu với [Lab 01](labs/Lab01-Counters-and-Timing/README.md), tạo testbench, thực hiện các trường hợp kiểm thử và lưu kết quả.
5. Hoàn thành lần lượt các lab còn lại. Tạo nhánh Git hoặc bản sao riêng để lưu phần thay đổi của từng bài.

Thông tin chi tiết về project nằm trong [`project/README.md`](project/README.md). Hướng dẫn commit và push nằm trong [`docs/GITHUB_SETUP.md`](docs/GITHUB_SETUP.md); quy tắc đóng góp nằm trong [`CONTRIBUTING.md`](CONTRIBUTING.md).

## Báo cáo và đánh giá

Sử dụng [mẫu báo cáo thực hành](docs/REPORT_TEMPLATE.md) cho từng lab. Bài nộp gồm:

- Mã nguồn và testbench đã thực hiện.
- Waveform mô phỏng hoặc ảnh/video chạy board, tùy yêu cầu từng bài.
- Bảng kết quả các trường hợp kiểm thử, thông số thiết lập và phiên bản mã nguồn.
- Giải thích nguyên lý, câu trả lời cho câu hỏi của lab và các lỗi đã xử lý.

Thang điểm gợi ý:

| Tiêu chí | Tỷ trọng |
|---|---|
| Thiết kế đúng yêu cầu, build/mô phỏng được | 40% |
| Kiểm thử đủ trường hợp và có bằng chứng | 30% |
| Giải thích nguyên lý và trả lời câu hỏi | 20% |
| Trình bày mã nguồn và báo cáo | 10% |

## An toàn và giới hạn hiện tại

- Không nối động cơ trực tiếp vào FPGA. Lần đầu thử động cơ phải kê bánh khỏi mặt bàn và giới hạn dòng nguồn.
- Kiểm tra chân kết nối trong [`robot_gamepad_v4.cst`](project/src/robot_gamepad_v4.cst); ngắt nguồn trước khi thay đổi dây nối.
- Ở chế độ AUTO, robot tiếp tục tìm line khi mất line. Phím BACK chỉ dừng trong MANUAL; cần công tắc ngắt nguồn động cơ độc lập để dừng khẩn cấp.
- Rút receiver USB và mất kết nối radio giữa tay cầm với receiver là hai tình huống kiểm thử riêng. RTL hiện tại chưa bảo đảm phát hiện mất radio để dừng động cơ.
- Giao diện USB qua GPIO đang ở mức thử nghiệm; chưa có chứng nhận tuân thủ USB.

## Trạng thái và nguồn mã

Bộ hướng dẫn được biên soạn từ tài liệu lab và đối chiếu với mã nguồn project v4. Repository hiện cung cấp hướng dẫn và RTL nền; chưa kèm bộ testbench, kết quả mô phỏng, kết quả đo phần cứng hoặc bitstream. Người học cần bổ sung bằng chứng từ các lần kiểm thử thực tế.

Thông tin về nguồn mã và quyền sử dụng được ghi trong [`project/UPSTREAM.md`](project/UPSTREAM.md). Repository chưa có giấy phép chung; tệp `project/src/gowin_pll60.v` có thông báo bản quyền của Gowin. Cần xác nhận quyền phân phối các thành phần và chọn giấy phép phù hợp cho phần nội dung thuộc quyền sở hữu trước khi phát hành công khai.
