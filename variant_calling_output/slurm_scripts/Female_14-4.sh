#!/bin/bash
#SBATCH --job-name=vc_Female_14-4
#SBATCH --partition=long
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=32G
#SBATCH --time=24:00:00
#SBATCH --output=/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/slurm_logs/Female_14-4.out
#SBATCH --error=/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/slurm_logs/Female_14-4.err

set -euo pipefail

# Load environment if needed
module load bwa samtools fastp java/jdk-23.37
# conda activate bioinfo

# R1="/NetScratch/FLOCAD/zqi1/Resequence/data/Female_14-4_1.fq.gz"
# R2="/NetScratch/FLOCAD/zqi1/Resequence/data/Female_14-4_2.fq.gz"
# TRIM_R1="/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/qc/Female_14-4_trimmed_1.fq.gz"
# TRIM_R2="/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/qc/Female_14-4_trimmed_2.fq.gz"

# # Quality control and trimming with fastp
# echo "Running fastp for Female_14-4..."
# fastp \
#     -i "$R1" \
#     -I "$R2" \
#     -o "$TRIM_R1" \
#     -O "$TRIM_R2" \
#     -h "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/qc/Female_14-4_fastp.html" \
#     -j "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/qc/Female_14-4_fastp.json" \
#     -w 8 \
#     --detect_adapter_for_pe \
#     --cut_front \
#     --cut_tail \
#     --qualified_quality_phred 20 \
#     --length_required 50

# echo "Aligning Female_14-4..."
# # Alignment
# bwa mem -t 8 -R "@RG\tID:Female_14-4\tSM:Female_14-4\tPL:ILLUMINA" "/K/FLOCAD/Bioinfo/Workspace/MarionV/Coccinia_v2/20240304_FINAL_genome/Coccinia_genome_XY.final_20240304.ChrOnly.fasta" "$TRIM_R1" "$TRIM_R2" > "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/aligned/Female_14-4.sam"
#
# # Convert to BAM, sort, and index
# echo "Converting to BAM and sorting Female_14-4..."
# samtools view -@ 8 -b "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/aligned/Female_14-4.sam" | samtools sort -@ 8 -o "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/sorted/Female_14-4.sorted.bam"
# rm "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/aligned/Female_14-4.sam"  # Remove SAM file to save space
#
# samtools index "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/sorted/Female_14-4.sorted.bam"
#
# echo "Marking duplicates for Female_14-4..."
# # Mark duplicates
# java -jar "/NetScratch/FLOCAD/zqi1/software/gatk-4.5.0.0/gatk-package-4.5.0.0-local.jar" MarkDuplicates \
#     -I "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/sorted/Female_14-4.sorted.bam" \
#     -O "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/dedup/Female_14-4.dedup.bam" \
#     -M "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/dedup/Female_14-4.metrics.txt" \
#     --CREATE_INDEX true

# Variant calling, 修改多线程参数
echo "Calling variants for Female_14-4..."

java -jar "/NetScratch/FLOCAD/zqi1/software/gatk-4.5.0.0/gatk-package-4.5.0.0-local.jar" HaplotypeCaller \
    -R "/K/FLOCAD/Bioinfo/Workspace/MarionV/Coccinia_v2/20240304_FINAL_genome/Coccinia_genome_XY.final_20240304.ChrOnly.fasta" \
    -I "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/dedup/Female_14-4.dedup.bam" \
    -O "/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output/variants/Female_14-4.g.vcf.gz" \
    -ERC GVCF \
    --native-pair-hmm-threads 8

echo "Completed processing Female_14-4"
