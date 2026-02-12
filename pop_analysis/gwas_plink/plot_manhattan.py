#!/usr/bin/env python3
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt

infile = "/NetScratch/FLOCAD/zqi1/Resequence/pop_analysis/gwas_plink/sex_gwas.assoc.logistic"
outfile = "/NetScratch/FLOCAD/zqi1/Resequence/pop_analysis/gwas_plink/sex_gwas.manhattan.png"

# PLINK output is whitespace-delimited; read only needed columns for speed
usecols = ["CHR", "BP", "P"]
with open(infile, "r") as fh:
    header = fh.readline().strip().split()
if "TEST" in header:
    usecols.append("TEST")
df = pd.read_csv(
    infile,
    sep=r"\s+",
    usecols=usecols,
    dtype={"CHR": "category"},
    engine="c",
)

# Keep ADD test if present
if "TEST" in df.columns:
    df = df[df["TEST"] == "ADD"]

# Clean P
if "P" not in df.columns:
    raise SystemExit("Column P not found in input file")

df = df[df["P"].notna()]
df = df[df["P"] > 0]

# Ensure BP numeric
if "BP" not in df.columns or "CHR" not in df.columns:
    raise SystemExit("Columns CHR/BP not found in input file")

df["BP"] = pd.to_numeric(df["BP"], errors="coerce")
df = df[df["BP"].notna()]

# Chromosome ordering: keep as they appear
chr_order = pd.Index(df["CHR"].astype(str).unique())
df["CHR"] = pd.Categorical(df["CHR"].astype(str), categories=chr_order, ordered=True)
df = df.sort_values(["CHR", "BP"])

# Compute cumulative position for Manhattan plot
chrom_max = df.groupby("CHR")["BP"].max()
chrom_start = chrom_max.cumsum().shift(fill_value=0)
offset = df["CHR"].map(chrom_start).astype("float64")
df["BP_cum"] = df["BP"].to_numpy() + offset.to_numpy()

# Plot
plt.figure(figsize=(14, 5), dpi=150)
colors = ["#4C72B0", "#55A868"]
for i, (chrom, d) in enumerate(df.groupby("CHR")):
    plt.scatter(d["BP_cum"], -np.log10(d["P"]), s=4, c=colors[i % 2], edgecolor="none")

# X-axis ticks at chromosome midpoints
ticks = chrom_start + chrom_max / 2
plt.xticks(ticks, chrom_max.index, rotation=0)
plt.xlabel("Chromosome")
plt.ylabel("-log10(P)")
plt.title("Manhattan Plot: sex_gwas.assoc.logistic")

plt.tight_layout()
plt.savefig(outfile)
print(f"Saved: {outfile}")
