# --- Stage 1: Build Frontend Assets ---
FROM node:18-slim AS frontend-builder
WORKDIR /app
# Install pnpm safely
RUN corepack enable && corepack prepare pnpm@latest --activate

# Copy project workspace files for caching frontend dependencies
COPY package.json pnpm-lock.yaml* pnpm-workspace.yaml* ./
# If the frontend is in a specific subdirectory (e.g., /frontend), adjust accordingly:
COPY . . 
RUN pnpm install --frozen-lockfile
RUN pnpm build

# --- Stage 2: Build Rust Backend ---
FROM rust:1.75-slim AS backend-builder
WORKDIR /app
RUN apt-get update && apt-get install -y pkg-config libssl-dev git clang LLD && rm -rf /var/lib/apt/lists/*

# Copy the entire workspace to compile the Rust binary
COPY . .
# Copy built frontend assets over to the backend asset directory if required by the Rust embedded server
# (Often Rust embeds the built frontend files via macro or looks in a specific relative path)
COPY --from=frontend-builder /app/dist ./dist 

# Build production binary
RUN cargo build --release

# --- Stage 3: Final Runner ---
FROM debian:bookworm-slim
WORKDIR /app

# Install runtime dependencies (git is heavily used by vibe-kanban to manage agent worktrees)
RUN apt-get update && apt-get install -y ca-certificates git openssh-client sqlite3 && rm -rf /var/lib/apt/lists/*

# Copy binary from backend builder
COPY --from=backend-builder /app/target/release/vibe-kanban /usr/local/bin/vibe-kanban

# Expose default port
EXPOSE 3000

# Set fallback environment variables
ENV PORT=3000
ENV RUST_LOG=info

# Execute binary
CMD ["vibe-kanban"]
