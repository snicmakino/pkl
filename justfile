install:
    zig build
    cp zig-out/bin/pkl ~/.local/bin/

test:
    zig build test

run *args:
    zig build run -- {{args}}
