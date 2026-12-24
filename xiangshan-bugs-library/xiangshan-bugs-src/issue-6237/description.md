The original design use resolve or fast train only (controlled by EnableFastTrain compile-time parameter)

Consider the following predict-execute flow:
s1 miss -> s3 miss -> resolve (s3 train) -> redirect -> s1 still miss -> s3 hit (s1 train) -> s1 hit

There will be an extra s1 miss after the first redirect caused by mispredict.

This commit use resolve as high priorty train source, the ideal flow will become: s1 miss -> s3 miss -> resolve(s1/3 train) -> redirect -> s1 hit -> s3 hit (s1 train again)

Hopefully this will reduce some override bubble
