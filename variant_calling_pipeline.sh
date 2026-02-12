#!/usr/bin/env bash
set -euo pipefail

# Variant Calling Pipeline for Coccinia grandis WGS data
# This script submits SLURM jobs for quality control, alignment, sorting, duplicate marking, and variant calling
#
# Prerequisites:
# - Tools: bwa, samtools, gatk, fastp
# - SLURM job scheduler
# - If using conda: conda activate your_bioinfo_env
# - Or load modules if available
# - Ensure reference genome is indexed

# Uncomment and modify the following lines if needed:
module load bwa samtools fastp java/jdk-23.37 # If using module system
# conda activate bioinfo  # If using conda environment

# Define paths
REFERENCE="/K/FLOCAD/Bioinfo/Workspace/MarionV/Coccinia_v2/20240304_FINAL_genome/Coccinia_genome_XY.final_20240304.ChrOnly.fasta"
DATA_DIR="/NetScratch/FLOCAD/zqi1/Resequence/data"
OUTPUT_DIR="/NetScratch/FLOCAD/zqi1/Resequence/variant_calling_output"
GATK_JAR="/NetScratch/FLOCAD/zqi1/software/gatk-4.5.0.0/gatk-package-4.5.0.0-local.jar"
THREADS=8    # Adjust based on available cores
QUEUE="long" # SLURM queue/partition

# # Create output directories
# mkdir -p "$OUTPUT_DIR/qc"
# mkdir -p "$OUTPUT_DIR/aligned"
# mkdir -p "$OUTPUT_DIR/sorted"
# mkdir -p "$OUTPUT_DIR/dedup"
# mkdir -p "$OUTPUT_DIR/variants"
# mkdir -p "$OUTPUT_DIR/slurm_scripts"
# mkdir -p "$OUTPUT_DIR/slurm_logs"
#
# # Index reference if not already done
# if [ ! -f "${REFERENCE}.bwt" ]; then
#     echo "Indexing reference genome..."
#     bwa index "$REFERENCE"
# fi
#
# if [ ! -f "${REFERENCE}.fai" ]; then
#     echo "Creating FAI index..."
#     samtools faidx "$REFERENCE"
# fi
#
# if [ ! -f "${REFERENCE%.fasta}.dict" ]; then
#     echo "Creating sequence dictionary..."
#     java -jar "$GATK_JAR" CreateSequenceDictionary -R "$REFERENCE" -O "${REFERENCE%.fasta}.dict"
# fi

# Get list of samples (assuming paired-end reads)
SAMPLES=$(ls "$DATA_DIR"/*_1.fq.gz | sed 's/_1\.fq\.gz$//' | xargs -n1 basename)

echo "Found samples: $SAMPLES"

# Submit jobs for each sample
JOB_IDS=""
for SAMPLE in $SAMPLES; do
  echo "Submitting job for sample: $SAMPLE"

  # Create SLURM script for this sample
  SLURM_SCRIPT="$OUTPUT_DIR/slurm_scripts/${SAMPLE}.sh"
  cat >"$SLURM_SCRIPT" <<EOF
#!/bin/bash
#SBATCH --job-name=vc_${SAMPLE}
#SBATCH --partition=$QUEUE
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=$THREADS
#SBATCH --mem=32G
#SBATCH --output=$OUTPUT_DIR/slurm_logs/${SAMPLE}.out
#SBATCH --error=$OUTPUT_DIR/slurm_logs/${SAMPLE}.err

set -euo pipefail

# Load environment if needed
module load bwa samtools fastp java/jdk-23.37
# conda activate bioinfo

# R1="$DATA_DIR/${SAMPLE}_1.fq.gz"
# R2="$DATA_DIR/${SAMPLE}_2.fq.gz"
# TRIM_R1="$OUTPUT_DIR/qc/${SAMPLE}_trimmed_1.fq.gz"
# TRIM_R2="$OUTPUT_DIR/qc/${SAMPLE}_trimmed_2.fq.gz"

# # Quality control and trimming with fastp
# echo "Running fastp for $SAMPLE..."
# fastp \\
#     -i "\$R1" \\
#     -I "\$R2" \\
#     -o "\$TRIM_R1" \\
#     -O "\$TRIM_R2" \\
#     -h "$OUTPUT_DIR/qc/${SAMPLE}_fastp.html" \\
#     -j "$OUTPUT_DIR/qc/${SAMPLE}_fastp.json" \\
#     -w $THREADS \\
#     --detect_adapter_for_pe \\
#     --cut_front \\
#     --cut_tail \\
#     --qualified_quality_phred 20 \\
#     --length_required 50

# echo "Aligning $SAMPLE..."
# # Alignment
# bwa mem -t $THREADS -R "@RG\\tID:$SAMPLE\\tSM:$SAMPLE\\tPL:ILLUMINA" "$REFERENCE" "\$TRIM_R1" "\$TRIM_R2" > "$OUTPUT_DIR/aligned/${SAMPLE}.sam"
#
# # Convert to BAM, sort, and index
# echo "Converting to BAM and sorting $SAMPLE..."
# samtools view -@ $THREADS -b "$OUTPUT_DIR/aligned/${SAMPLE}.sam" | samtools sort -@ $THREADS -o "$OUTPUT_DIR/sorted/${SAMPLE}.sorted.bam"
# rm "$OUTPUT_DIR/aligned/${SAMPLE}.sam"  # Remove SAM file to save space
#
# samtools index "$OUTPUT_DIR/sorted/${SAMPLE}.sorted.bam"
#
# echo "Marking duplicates for $SAMPLE..."
# # Mark duplicates
# java -jar "$GATK_JAR" MarkDuplicates \\
#     -I "$OUTPUT_DIR/sorted/${SAMPLE}.sorted.bam" \\
#     -O "$OUTPUT_DIR/dedup/${SAMPLE}.dedup.bam" \\
#     -M "$OUTPUT_DIR/dedup/${SAMPLE}.metrics.txt" \\
#     --CREATE_INDEX true

# Variant calling, 修改多线程参数
echo "Calling variants for $SAMPLE..."

java -jar "$GATK_JAR" HaplotypeCaller \\
    -R "$REFERENCE" \\
    -I "$OUTPUT_DIR/dedup/${SAMPLE}.dedup.bam" \\
    -O "$OUTPUT_DIR/variants/${SAMPLE}.g.vcf.gz" \\
    -ERC GVCF \\
    --native-pair-hmm-threads $THREADS

echo "Completed processing $SAMPLE"
EOF

  # Submit the job
  JOB_ID=$(sbatch "$SLURM_SCRIPT" | awk '{print $4}')
  JOB_IDS="$JOB_IDS:$JOB_ID"
  echo "Submitted job $JOB_ID for $SAMPLE"
done

# Remove leading colon
JOB_IDS=${JOB_IDS#:}

# Create and submit combine job that depends on all sample jobs
COMBINE_SCRIPT="$OUTPUT_DIR/slurm_scripts/combine_variants.sh"
cat >"$COMBINE_SCRIPT" <<EOF
#!/bin/bash
#SBATCH --job-name=vc_combine
#SBATCH --partition=$QUEUE
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --output=$OUTPUT_DIR/slurm_logs/combine.out
#SBATCH --error=$OUTPUT_DIR/slurm_logs/combine.err
#SBATCH --dependency=afterok:$JOB_IDS

set -euo pipefail

# Load environment if needed
module load java/jdk-23.37
# conda activate bioinfo

# Combine GVCFs and genotype
echo "Combining GVCFs..."
mapfile -t GVCFS < <(ls "$OUTPUT_DIR/variants"/*.g.vcf.gz)
if [ \${#GVCFS[@]} -eq 0 ]; then
  echo "No GVCF files found in $OUTPUT_DIR/variants" >&2
  exit 1
fi
GVCF_ARGS=()
for f in "\${GVCFS[@]}"; do
  GVCF_ARGS+=("-V" "\$f")
done
java -jar "$GATK_JAR" CombineGVCFs \\
    -R "$REFERENCE" \\
    "\${GVCF_ARGS[@]}" \\
    -O "$OUTPUT_DIR/variants/combined.g.vcf.gz"

echo "Genotyping combined GVCF..."
java -jar "$GATK_JAR" GenotypeGVCFs \\
    -R "$REFERENCE" \\
    -V "$OUTPUT_DIR/variants/combined.g.vcf.gz" \\
    -O "$OUTPUT_DIR/variants/final.vcf.gz"

echo "Variant calling pipeline completed. Output: $OUTPUT_DIR/variants/final.vcf.gz"
EOF

# Submit combine job
COMBINE_JOB_ID=$(sbatch "$COMBINE_SCRIPT" | awk '{print $4}')
echo "Submitted combine job $COMBINE_JOB_ID depending on sample jobs $JOB_IDS"

echo "All jobs submitted. Check SLURM queue with 'squeue -u \$USER'"
