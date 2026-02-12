#!/bin/bash
#SBATCH --job-name=vc_combine
#SBATCH --partition=long
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --output=/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/slurm_logs/combine.out
#SBATCH --error=/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/slurm_logs/combine.err

set -euo pipefail

# Load environment if needed
module load java/jdk-23.37
# conda activate bioinfo

# Combine GVCFs and genotype
echo "Combining GVCFs..."
mapfile -t GVCFS < <(ls "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants"/*.g.vcf.gz)
if [ ${#GVCFS[@]} -eq 0 ]; then
  echo "No GVCF files found in /NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants" >&2
  exit 1
fi
GVCF_ARGS=()
for f in "${GVCFS[@]}"; do
  GVCF_ARGS+=("-V" "$f")
done
java -jar "/NetScratch/FLOCAD/zqi1/software/gatk-4.5.0.0/gatk-package-4.5.0.0-local.jar" CombineGVCFs \
    -R "/K/FLOCAD/Bioinfo/Workspace/MarionV/Coccinia_v2/20240304_FINAL_genome/Coccinia_genome_XY.final_20240304.ChrOnly.fasta" \
    "${GVCF_ARGS[@]}" \
    -O "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/combined.g.vcf.gz"

echo "Genotyping combined GVCF..."
java -jar "/NetScratch/FLOCAD/zqi1/software/gatk-4.5.0.0/gatk-package-4.5.0.0-local.jar" GenotypeGVCFs \
    -R "/K/FLOCAD/Bioinfo/Workspace/MarionV/Coccinia_v2/20240304_FINAL_genome/Coccinia_genome_XY.final_20240304.ChrOnly.fasta" \
    -V "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/combined.g.vcf.gz" \
    -O "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/final.vcf.gz"

echo "Variant calling pipeline completed. Output: /NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/final.vcf.gz"
