# Server Stats

A Bash script for displaying basic server performance statistics on Linux systems.

## Features

- Total CPU usage
- Total memory usage (used, free, and percentage)
- Total disk usage (used, free, and percentage)
- Top 5 processes by CPU usage
- Top 5 processes by memory usage

## Additional Features

- Operating system version
- System uptime
- Load average
- Logged-in users
- Failed login attempts

## Requirements

- Linux operating system
- Bash
- Standard Linux utilities: `top`, `free`, `df`, `ps`, `uptime`, and `who`

## Usage

Make the script executable:

```bash
chmod +x server-stats.sh
```

Run the script:

```bash
./server-stats.sh
```

## Project

This project is part of the [roadmap.sh Server Stats](https://roadmap.sh/projects/server-stats) challenge.
