#!/usr/bin/env bash
#SBATCH -J pop_pi_fst_density_annot
#SBATCH -p long
#SBATCH -c 8
#SBATCH --mem=32G
#SBATCH -o %x.%j.out
#SBATCH -e %x.%j.err

set -euo pipefail

module load bcftools/1.20
module load vcftools/0.1.16
module load samtools/1.22

VCF="/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/hardfilter_out/pass.gtfiltered.vcf.gz"
THREADS="${SLURM_CPUS_PER_TASK:-8}"

# 你的群体文件
FEMALE="female.txt"
MALE="male.txt"

mkdir -p results

echo "[1] Make biallelic SNP VCF..."
bcftools view -v snps -m2 -M2 -Oz -o results/pass.biallelic.snps.vcf.gz "${VCF}"
bcftools index -f results/pass.biallelic.snps.vcf.gz

echo "[2] Pi (10kb window, 5kb step)..."
vcftools --gzvcf results/pass.biallelic.snps.vcf.gz \
  --keep "${FEMALE}" \
  --window-pi 10000 --window-pi-step 5000 \
  --out results/pi.female

vcftools --gzvcf results/pass.biallelic.snps.vcf.gz \
  --keep "${MALE}" \
  --window-pi 10000 --window-pi-step 5000 \
  --out results/pi.male

echo "[3] Fst (WeirCockerham, 10kb window, 5kb step)..."
vcftools --gzvcf results/pass.biallelic.snps.vcf.gz \
  --weir-fst-pop "${FEMALE}" \
  --weir-fst-pop "${MALE}" \
  --fst-window-size 10000 --fst-window-step 5000 \
  --out results/fst.female_vs_male

echo "[4] SNP density (10kb)..."
vcftools --gzvcf results/pass.biallelic.snps.vcf.gz \
  --SNPdensity 10000 \
  --out results/snp_density.10kb

echo "Done. Outputs are in results/"
