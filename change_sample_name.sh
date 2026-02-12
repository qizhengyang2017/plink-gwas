#!/usr/bin/env bash
set -euo pipefail

src_dir="/NetScratch/FLOCAD/zqi1/Resequence/WGS_of_22_accessions_of_Coccinia_grandis_including_both_male_and_female_plants"
map_txt="${src_dir}/Sample_info_grandis.txt"
out_dir="/NetScratch/FLOCAD/zqi1/Resequence/data"

mkdir -p "$out_dir"

# 跳过表头，按 Sample(列1) Gender(列2) ID(列3) 读取
awk 'NR>1 {print $1, $2, $3}' "$map_txt" | while read -r sample gender id; do
  r1="${src_dir}/${id}_good_1.fq.gz"
  r2="${src_dir}/${id}_good_2.fq.gz"
  new_prefix="${gender}_${sample}"

  ln -sf "$r1" "${out_dir}/${new_prefix}_1.fq.gz"
  ln -sf "$r2" "${out_dir}/${new_prefix}_2.fq.gz"
done

