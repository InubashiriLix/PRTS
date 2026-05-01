# PRTS Development Tasks
# https://github.com/casey/just

# === Build ===
build:
    cargo build --workspace

build-release:
    cargo build --workspace --release

# === C++ ===
build-cpp:
    cmake -B cpp/build -S cpp -DCMAKE_BUILD_TYPE=Release
    cmake --build cpp/build --parallel

build-cpp-debug:
    cmake -B cpp/build -S cpp -DCMAKE_BUILD_TYPE=Debug
    cmake --build cpp/build --parallel

# === Check ===
check:
    cargo check --workspace --all-targets

lint:
    cargo clippy --workspace --all-targets -- -D warnings
    cargo fmt --all -- --check

lint-fix:
    cargo clippy --workspace --all-targets --fix --allow-dirty
    cargo fmt --all

lint-cpp:
    clang-format --dry-run --Werror cpp/src/*.cpp cpp/include/prts/*.h

lint-cpp-fix:
    clang-format -i cpp/src/*.cpp cpp/include/prts/*.h

# === Test ===
test:
    cargo test --workspace

test-cpp:
    cd cpp/build && ctest --output-on-failure

test-all: test test-cpp

# === Watch ===
watch:
    cargo watch -x check -x test -x clippy

# === Run ===
run-daemon:
    cargo run --bin prtsd

run-tui:
    cargo run --bin prts

# === Dev Setup ===
dev-setup:
    rustup component add clippy rustfmt
    cargo install cargo-watch just

dev-setup-cpp:
    sudo apt-get install -y cmake build-essential clang-format libonnxruntime-dev

# === Clean ===
clean:
    cargo clean
    rm -rf cpp/build
    rm -rf web/dist web/node_modules
