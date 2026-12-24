When there is a vector inactive entry, STA won't write to the entry, and `handleFinish` won't be cleared, which leads to unexpected `uncacheMove`.
