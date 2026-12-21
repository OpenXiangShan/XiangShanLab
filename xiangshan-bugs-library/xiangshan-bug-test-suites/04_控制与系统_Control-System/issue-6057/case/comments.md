# Comments for #6057

## ra4ing @ 2026-06-05T08:33:52Z

[mtval_wrong_instruction_repro.zip](https://github.com/user-attachments/files/28630773/mtval_wrong_instruction_repro.zip)

## Yan-Muzi @ 2026-06-06T08:30:08Z

This looks like a known issue. Have you tried this on the latest commit of kunminghu-v2?

## ra4ing @ 2026-06-08T16:12:44Z

@Yan-Muzi  I tested on the latest kunminghu-v2 commit ef48f89bd and the issue still reproduces.

## sinceforYy @ 2026-06-10T08:11:37Z

Thanks for your issue.
This is a bug that is currently being fixed.

## sinceforYy @ 2026-06-11T04:17:35Z

@ra4ing 

I have already submitted a PR to resolve this bug. [fix(TrapInst): fix temporarily stored trapInstInfo generation](https://github.com/OpenXiangShan/XiangShan/pull/6084)

You can cherry-pick it to run your test cases.

Since the test case will enter the loop after success, I constructed a test case with the same instruction flow and successfully ran it.

<img width="529" height="120" alt="Image" src="https://github.com/user-attachments/assets/3ea9e47a-c6f5-4d84-8810-d75025824f38" />
