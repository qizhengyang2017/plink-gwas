#!/bin/bash
#SBATCH --job-name=gatk_selectVarints
#SBATCH --partition=long
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=16G
#SBATCH --output=selectVariants.out
#SBATCH --error=selectVariants.err

set -euo pipefail

module load java/jdk-23.37

# SNP
java -Xmx8g -jar /NetScratch/FLOCAD/zqi1/software/gatk-4.5.0.0/gatk-package-4.5.0.0-local.jar \
  SelectVariants \
  -R /K/FLOCAD/Bioinfo/Workspace/MarionV/Coccinia_v2/20240304_FINAL_genome/Coccinia_genome_XY.final_20240304.ChrOnly.fasta \
  -V /NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/hardfilter_out/pass.gtfiltered.vcf.gz \
  --select-type-to-include SNP \
  -O /NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/hardfilter_out/pass.snps.vcf.gz

# INDEL
java -Xmx8g -jar /NetScratch/FLOCAD/zqi1/software/gatk-4.5.0.0/gatk-package-4.5.0.0-local.jar \
  SelectVariants \
  -R /K/FLOCAD/Bioinfo/Workspace/MarionV/Coccinia_v2/20240304_FINAL_genome/Coccinia_genome_XY.final_20240304.ChrOnly.fasta \
  -V /NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/hardfilter_out/pass.gtfiltered.vcf.gz \
  --select-type-to-include INDEL \
  -O /NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/hardfilter_out/pass.indels.vcf.gz
