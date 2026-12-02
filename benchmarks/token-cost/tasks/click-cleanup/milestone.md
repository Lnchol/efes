# Isolated filesystem cleanup

## Verified

- This work starts from Click 8.3.1.
- The current context manager creates and enters a temporary directory. With the default location, the directory is removed on exit. With a caller-supplied parent directory, it is retained.
- Existing filesystem tests cover ordinary context exits with and without a caller-supplied parent directory.

## Reported

- A caller wants to choose whether Click retains the created directory independently of where it is created.
- The caller also wants their working directory restored after an exception in the context block.

## Remaining

- The requested cleanup choice and regression tests are pending.
