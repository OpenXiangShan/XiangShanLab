1. Changed Dcache's 128bitReq to access addresses with 128bit alignment.

2. Minorly refactored the misaligned hardware implementation, but due to other constraints, there was no significant performance gain. Currently, the detection of the Linux kernel startup shows a performance improvement of about ~4 times (misaligned). It is foreseeable that with the refactoring of other components, there is still room for further improvement in misaligned performance.

3. **Supports vector misaligned access.**

4. Unreasonable assertions in the `Sbuffer` have been removed.

5. To support the new misaligned implementation, the blocking condition of the `forwarding fault` of `LoadQueueReplay` has been changed to not detect the item where `sqIdx` is located. In theory, this will bring a very small performance gain, but now we have encountered other problems.

6. According to the requirements, it is best not to set `rfwen` when the Load instruction does not need to issue a `wakeup`.

7. For instructions with vectors or other multiple `uop`, it is necessary to determine whether `robIdx` is the same before comparing `uopIdx`. Although there is no error if `isNotBefore` is used, we can use the clearer and more concise `===` to make the determination.

---

At present, it can pass the basic test normally. but we haven't received the timing report yet.
At the same time, the commit(https://github.com/OpenXiangShan/XiangShan/pull/3994/commits/80147fa58493b44d5f602217d45fd3e97f137799) (see here https://github.com/OpenXiangShan/XiangShan/pull/4001) has unknown performance fluctuations, and the cause is being queried.
The pr can be plugged in at any time, and performance fluctuations and possible timing issues can be resolved later.
You can also wait for performance fluctuations to be identified before incorporating the pr.
