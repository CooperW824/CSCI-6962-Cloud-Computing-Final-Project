#!/usr/bin/env python3
"""Generate strong scaling, weak scaling, and phase breakdown plots from ./results."""

import argparse
import glob
import os

import matplotlib.pyplot as plt
import pandas as pd

PHASES = [
    ("read_distribute_s", "Read & Distribute"),
    ("gaussian_elimination_s", "Processing (Gaussian Elimination)"),
    ("gather_write_s", "Gather & Write"),
]


def load_results(results_dir):
    files = sorted(glob.glob(os.path.join(results_dir, "*.csv")))
    if not files:
        raise SystemExit(f"No CSV files found in {results_dir}")
    df = pd.concat((pd.read_csv(f) for f in files), ignore_index=True)
    return df[df["status"] == "ok"]


def plot_strong_scaling(df, out_dir):
    strong = df[df["experiment"] == "strong"]
    means = (
        strong.groupby(["environment", "processes"])["gaussian_elimination_s"]
        .mean()
        .reset_index()
    )

    fig, ax = plt.subplots(figsize=(8, 5))
    for env, group in means.groupby("environment"):
        group = group.sort_values("processes")
        ax.plot(group["processes"], group["gaussian_elimination_s"], marker="o", label=env)

    procs = sorted(means["processes"].unique())
    ax.set_xscale("log", base=2)
    ax.set_xticks(procs)
    ax.set_xticklabels([str(p) for p in procs])
    ax.set_xlabel("Processes")
    ax.set_ylabel("Average gaussian_elimination (s)")
    ax.set_title("Strong Scaling Results")
    ax.grid(True, alpha=0.3)
    ax.legend(title="Execution environment")
    fig.tight_layout()
    fig.savefig(os.path.join(out_dir, "strong_scaling.png"), dpi=150)
    plt.close(fig)


def plot_weak_scaling(df, out_dir):
    weak = df[df["experiment"] == "weak"]
    means = (
        weak.groupby(["environment", "matrix_exponent", "processes"])["gaussian_elimination_s"]
        .mean()
        .reset_index()
    )

    fig, ax = plt.subplots(figsize=(8, 5))
    for env, group in means.groupby("environment"):
        group = group.sort_values("matrix_exponent")
        ax.plot(group["matrix_exponent"], group["gaussian_elimination_s"], marker="o", label=env)

    exps = sorted(means["matrix_exponent"].unique())
    procs_by_exp = means.groupby("matrix_exponent")["processes"].first()
    ax.set_xticks(exps)
    ax.set_xticklabels([f"n={e}\np={procs_by_exp[e]}" for e in exps])
    ax.set_xlabel("Matrix exponent (n) / Processes (p)")
    ax.set_ylabel("Average gaussian_elimination (s)")
    ax.set_title("Weak Scaling Results")
    ax.grid(True, alpha=0.3)
    ax.legend(title="Execution environment")
    fig.tight_layout()
    fig.savefig(os.path.join(out_dir, "weak_scaling.png"), dpi=150)
    plt.close(fig)


def plot_phase_bars(df, out_dir):
    # Phase breakdown uses the strong scaling runs (n fixed), averaged over all trials and process counts.
    strong = df[df["experiment"] == "strong"]
    envs = sorted(strong["environment"].unique())
    means = strong.groupby("environment")[[p for p, _ in PHASES]].mean().reindex(envs)
    stds = strong.groupby("environment")[[p for p, _ in PHASES]].std().reindex(envs)

    for column, label in PHASES:
        fig, ax = plt.subplots(figsize=(8, 5))
        ax.bar(envs, means[column], yerr=stds[column], capsize=5, color="tab:blue")
        ax.set_xlabel("Execution environment")
        ax.set_ylabel("Average time (s)")
        ax.set_title(f"{label} Time by Execution Environment")
        ax.grid(True, axis="y", alpha=0.3)
        fig.tight_layout()
        filename = column.replace("_s", "") + ".png"
        fig.savefig(os.path.join(out_dir, f"bar_{filename}"), dpi=150)
        plt.close(fig)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    default_results = os.path.join(here, "..", "results")

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--results-dir", default=default_results, help="Directory containing result CSVs")
    parser.add_argument("--out-dir", default=None, help="Directory for output plots (default: <results-dir>/plots)")
    args = parser.parse_args()

    out_dir = args.out_dir or os.path.join(args.results_dir, "plots")
    os.makedirs(out_dir, exist_ok=True)

    df = load_results(args.results_dir)
    plot_strong_scaling(df, out_dir)
    plot_weak_scaling(df, out_dir)
    plot_phase_bars(df, out_dir)
    print(f"Saved plots to {out_dir}")


if __name__ == "__main__":
    main()
