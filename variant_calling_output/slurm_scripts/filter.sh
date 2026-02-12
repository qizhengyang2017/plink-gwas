#!/bin/bash
#SBATCH -J gatk_hardfilter
#SBATCH -p long
#SBATCH -c 8
#SBATCH --mem=32G
#SBATCH -o %x.%j.out
#SBATCH -e %x.%j.err

set -euo pipefail

# ========= 用户需要改的参数 =========
VCF_IN="/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/final.vcf.gz"
REF="/K/FLOCAD/Bioinfo/Workspace/MarionV/Coccinia_v2/20240304_FINAL_genome/Coccinia_genome_XY.final_20240304.ChrOnly.fasta" # 用于部分工具/一致性（强烈建议填写）
OUTDIR="/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/hardfilter_out"
THREADS="${SLURM_CPUS_PER_TASK:-8}"

# 基因型层面过滤（常用）
MIN_DP=5
MIN_GQ=20

# ========= 环境（按你集群情况改）=========
module load java/jdk-23.37
module load bcftools/1.20

BCFTOOLS="bcftools"
GATK="/NetScratch/FLOCAD/zqi1/software/gatk-4.5.0.0/gatk-package-4.5.0.0-local.jar"

mkdir -p "${OUTDIR}"

echo "Input VCF: ${VCF_IN}"
echo "Reference: ${REF}"
echo "Threads:   ${THREADS}"
echo "Outdir:    ${OUTDIR}"

# ========= 1) 分离 SNP / INDEL =========
echo "[1/6] Select SNPs/INDELs..."
java -Xmx18g -jar ${GATK} SelectVariants \
  -R "${REF}" \
  -V "${VCF_IN}" \
  --select-type-to-include SNP \
  -O "${OUTDIR}/raw.snps.vcf.gz"

java -Xmx18g -jar ${GATK} SelectVariants \
  -R "${REF}" \
  -V "${VCF_IN}" \
  --select-type-to-include INDEL \
  -O "${OUTDIR}/raw.indels.vcf.gz"

# ========= 2) SNP 硬过滤（常用阈值）=========
# 常用过滤表达式（SNP）：
# QD < 2.0
# FS > 60.0
# SOR > 3.0
# MQ < 40.0
# MQRankSum < -12.5
# ReadPosRankSum < -8.0
echo "[2/6] VariantFiltration for SNPs..."
java -Xmx18g -jar ${GATK} VariantFiltration \
  -R "${REF}" \
  -V "${OUTDIR}/raw.snps.vcf.gz" \
  --filter-name "SNP_QD2" --filter-expression "QD < 2.0" \
  --filter-name "SNP_FS60" --filter-expression "FS > 60.0" \
  --filter-name "SNP_SOR3" --filter-expression "SOR > 3.0" \
  --filter-name "SNP_MQ40" --filter-expression "MQ < 40.0" \
  --filter-name "SNP_MQRankSum-12.5" --filter-expression "MQRankSum < -12.5" \
  --filter-name "SNP_ReadPosRankSum-8" --filter-expression "ReadPosRankSum < -8.0" \
  -O "${OUTDIR}/filtered.snps.vcf.gz"

# ========= 3) INDEL 硬过滤（常用阈值）=========
# 常用过滤表达式（INDEL）：
# QD < 2.0
# FS > 200.0
# SOR > 10.0
# ReadPosRankSum < -20.0
echo "[3/6] VariantFiltration for INDELs..."
java -Xmx18g -jar ${GATK} VariantFiltration \
  -R "${REF}" \
  -V "${OUTDIR}/raw.indels.vcf.gz" \
  --filter-name "INDEL_QD2" --filter-expression "QD < 2.0" \
  --filter-name "INDEL_FS200" --filter-expression "FS > 200.0" \
  --filter-name "INDEL_SOR10" --filter-expression "SOR > 10.0" \
  --filter-name "INDEL_ReadPosRankSum-20" --filter-expression "ReadPosRankSum < -20.0" \
  -O "${OUTDIR}/filtered.indels.vcf.gz"

# ========= 4) 合并回一个 VCF =========
echo "[4/6] Merge SNP+INDEL..."
${BCFTOOLS} concat -a -Oz --threads ${THREADS} \
  -o "${OUTDIR}/filtered.all.vcf.gz" \
  "${OUTDIR}/filtered.snps.vcf.gz" \
  "${OUTDIR}/filtered.indels.vcf.gz"

${BCFTOOLS} index -f "${OUTDIR}/filtered.all.vcf.gz"

# ========= 5) 只保留 PASS 位点（位点层面过滤完成）=========
echo "[5/6] Keep only PASS variants..."
${BCFTOOLS} view --threads ${THREADS} -f PASS -Oz \
  -o "${OUTDIR}/pass.all.vcf.gz" \
  "${OUTDIR}/filtered.all.vcf.gz"

${BCFTOOLS} index -f "${OUTDIR}/pass.all.vcf.gz"

# ========= 6) 基因型层面：DP/GQ 不足的置为缺失 ./.
# 这一步很适合你这种很多样本 ./., DP 很低的情况
echo "[6/6] Set low-quality genotypes to missing (DP<${MIN_DP} or GQ<${MIN_GQ})..."
${BCFTOOLS} +setGT "${OUTDIR}/pass.all.vcf.gz" -Oz \
  -o "${OUTDIR}/pass.gtfiltered.vcf.gz" \
  -- -t q -n . -i "FMT/DP<${MIN_DP} || FMT/GQ<${MIN_GQ}"

${BCFTOOLS} index -f "${OUTDIR}/pass.gtfiltered.vcf.gz"

echo "Done!"
echo "Final output: ${OUTDIR}/pass.gtfiltered.vcf.gz"
