# Source Attribution and Usage Rights

The project and RTL in this directory now use the supplied `v3_mecanum_joystick_trai_PID/v3` folder as their baseline, replacing the earlier `v4` copy. Modules whose executable logic is identical retain their existing English comments. Vietnamese comments in imported modules are translated into English. The local timing fix in `gamepad_mode_control.v` precomputes the original axis-scaling function into constant lookup tables; the other 17 RTL modules preserve the supplied executable code. The V3 project, constraints, and six testbenches are included; two testbench assumptions were corrected and scaling coverage extended as described in [`sim/README.md`](sim/README.md). The original workspace source folder is unchanged.

An upstream repository URL and source commit were not supplied with this folder. Add verifiable author, revision, and usage information when available.

No repository-wide license is assumed for this project. The file `src/gowin_pll60.v` contains a Gowin Semiconductor Corporation copyright notice. Check the distribution rights for that IP before publishing a public copy. Do not remove the copyright notice. If permission to share has not been confirmed, keep your copy private or exclude the vendor IP file from your release and provide instructions for students to generate equivalent IP using Gowin EDA.

Build outputs, bitstreams, and hardware measurement data are not included in this lab package. The module simulation result and its limitations are recorded in [`sim/README.md`](sim/README.md). Publish only results from tests actually performed and describe the test environment.
