#!/usr/bin/env bash
#SBATCH -J plink_sex_gwas
#SBATCH -p long
#SBATCH -c 8
#SBATCH --mem=32G
#SBATCH -o %x.%j.out
#SBATCH -e %x.%j.err

set -euo pipefail

eval "$($MAMBA_EXE shell hook --shell bash)"
micromamba activate plink19
plink --version

module load bcftools/1.20
module load vcftools/0.1.16
module load samtools/1.22

# VCF="/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/hardfilter_out/pass.all.vcf.gz"
# # VCF="/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/hardfilter_out/pass.gtfiltered.vcf.gz"
# THREADS="${SLURM_CPUS_PER_TASK:-8}"
#
# echo "[1] Make biallelic SNP VCF..."
# bcftools view -v snps -m2 -M2 -Oz -o pass.biallelic.snps.vcf.gz "${VCF}"
# bcftools index -f pass.biallelic.snps.vcf.gz
#
# # ====== 输入（你当前目录已经有这个软链接）======
VCF="pass.biallelic.snps.vcf.gz"
#
# # ====== 输出目录 ======
OUTDIR="gwas_plink"
# mkdir -p "${OUTDIR}"
PREFIX="${OUTDIR}/sex_gwas"

# ====== QC 参数（可按数据深度调整）======
MIND=0.1 # 样本缺失率 >10% 去除
GENO=0.1 # 位点缺失率 >10% 去除
MAF=0.01 # MAF<0.05 去除（样本少时可改成0.01）

# ====== 0) 生成表型文件：FID IID PHENO ======
# PLINK二分类：1=control, 2=case
# 这里设 Female=1, Male=2（只影响OR方向，不影响P值）
echo "[0] Make phenotype file from VCF sample IDs..."
bcftools query -l "${VCF}" >"${OUTDIR}/samples.txt"

awk 'BEGIN{OFS="\t"}
{
  id=$1
  ph=0
  if (id ~ /^Female_/) ph=1
  else if (id ~ /^Male_/) ph=0
  print id, id, ph
}' "${OUTDIR}/samples.txt" >"${OUTDIR}/sex.pheno"

# ====== 1) VCF -> PLINK BED ======
# 非标准染色体名常需要 --allow-extra-chr
# echo "[1] Convert VCF to PLINK bed..."
# plink --vcf "${VCF}" \
#   --double-id \
#   --allow-extra-chr \
#   --keep-allele-order \
#   --make-bed \
#   --out "${PREFIX}.raw"
#
# # ====== 2) QC过滤 ======
# echo "[2] QC filtering (mind=${MIND}, geno=${GENO}, maf=${MAF})..."
# plink --bfile "${PREFIX}.raw" \
#   --mind "${MIND}" \
#   --geno "${GENO}" \
#   --maf "${MAF}" \
#   --allow-extra-chr \
#   --make-bed \
#   --out "${PREFIX}.qc"
#
# ====== 3) Logistic GWAS ======
# plink --bfile "${PREFIX}.qc" \
# echo "[3] Logistic regression GWAS..."
#   --pheno "${OUTDIR}/sex.pheno" \
#   --logistic --hide-covar --ci 0.95 \
#   --1 \
#   --allow-no-sex \
#   --allow-extra-chr \
#   --out "${PREFIX}"

RES="${PREFIX}.assoc.logistic"

# ====== 4) Bonferroni (alpha=0.01) ======
ALPHA=0.01
echo "[4] Bonferroni threshold (alpha=${ALPHA})..."
M=$(awk 'NR>1 && $5=="ADD" && $NF!="NA" {c++} END{print c+0}' "${RES}")
if [ "${M}" -le 0 ]; then
  echo "ERROR: No valid ADD tests found in ${RES}" >&2
  exit 1
fi

THR=$(awk -v a="${ALPHA}" -v m="${M}" 'BEGIN{printf "%.12g", a/m}')
{
  echo "alpha=${ALPHA}"
  echo "number_of_tests_m=${M}"
  echo "bonferroni_threshold=${THR}"
} | tee "${OUTDIR}/bonferroni.txt"

# ====== 5) 提取显著位点 ======
echo "[5] Extract significant SNPs (P < ${THR})..."
awk -v thr="${THR}" 'BEGIN{OFS="\t"}
NR==1{print $0; next}
$5=="ADD" && $NF!="NA" && ($NF+0) < thr {print $0}
' "${RES}" >"${OUTDIR}/significant.sex_assoc.logistic.txt"

awk 'NR>1{print $2}' "${OUTDIR}/significant.sex_assoc.logistic.txt" \
  >"${OUTDIR}/significant.snplist.txt"

echo "Done."
echo "GWAS result: ${RES}"
echo "Bonferroni info: ${OUTDIR}/bonferroni.txt"
echo "Significant table: ${OUTDIR}/significant.sex_assoc.logistic.txt"
echo "Significant SNP list: ${OUTDIR}/significant.snplist.txt"
