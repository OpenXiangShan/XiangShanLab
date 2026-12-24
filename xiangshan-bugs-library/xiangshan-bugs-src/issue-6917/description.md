JumpUnit creates a backend redirect upon misprediction or backend fault, but zeroes the redirect bundle and does not assign redirect.isRVC from io.in.bits.ctrl.isRVC. As a result, backend redirects for compressed jump instructions (e.g. c.jr) had isRVC cleared to false.

Assign redirect.isRVC := io.in.bits.ctrl.isRVC.get to preserve compressed instruction metadata on backend redirects.

Fixes #6000

Assisted-by: Antigravity:gemini-3.8-flash [run_command] [edit_file]
