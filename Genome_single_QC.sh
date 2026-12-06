#!/bin/bash
set -euo pipefail

# ============================================================
# GENOME QC PIPELINE (QUAST, BUSCO, Merqury, Teloscope)
#
# Uso:
#   ./Genome_single_QC.sh <assembly_hap1.fa> <out_dir>
#
# Exemplo:
#   ./Genome_single_QC.sh 3.hifiasm_l3/Cbr_hap1.fa 4.qc_genoma
# ============================================================
# ============================================================
# CONFIGURAÇÕES
# ============================================================

BUSCO_lineage="/media/lgbio-nas1/lcorvalan/Cbr_genome/Cbr_2026/busco_downloads/lineages/malpighiales_odb12"
MERYL="/media/lgbio-nas1/lcorvalan/Cbr_genome/Cbr_genome/3.genome_size/Cbr_q20_l5000_k31.meryl"
THREADS=30

# ============================================================
# ARGUMENTOS
# ============================================================

if [ "$#" -ne 2 ]; then
    echo
    echo "ERRO: número incorreto de argumentos."
    echo
    echo "Uso:"
    echo "  $0 <assembly_hap1.fa> <out_dir>"
    echo
    exit 1
fi
FASTA_hap1=$(realpath "$1")
OUTDIR=$(realpath -m "$2")
if [ ! -f "$FASTA_hap1" ]; then
    echo "ERRO: arquivo não encontrado: $FASTA_hap1"
    exit 1
fi
[ -e "$MERYL" ] || { echo "ERRO: banco Meryl não encontrado: $MERYL"; exit 1; }
[ -d "$BUSCO_lineage" ] || { echo "ERRO: lineage BUSCO não encontrado: $BUSCO_lineage"; exit 1; }

# ============================================================
# DIRETÓRIO DE SAÍDA
# ============================================================
mkdir -p "$OUTDIR"

cd "$OUTDIR"
# ============================================================
# AMBIENTE
# ============================================================

for CMD in quast.py merqury.sh; do
    command -v "$CMD" >/dev/null 2>&1 || { echo "ERRO: $CMD não encontrado."; exit 1; }
done
# ============================================================
# 1. QUAST
# ============================================================

echo "1. Rodando QUAST"

quast.py -t "$THREADS" -o Quast \
    --labels "hap1" \
    "$FASTA_hap1"

# ============================================================
# 2. BUSCO
# ============================================================
echo "2. Rodando BUSCO hap1"

source /usr/local/bin/miniconda/miniconda3/etc/profile.d/conda.sh

export _JAVA_OPTIONS="-Xmx300G"

set +u

conda activate busco

set -u

busco -i "$FASTA_hap1" \
    -l "$BUSCO_lineage" \
    -m genome \
    -o Busco_hap1 \
    -c "$THREADS" \
    -f --offline

set +u

conda deactivate

set -u
# ============================================================
# 3. MERQURY
# ============================================================
echo "3. Rodando Merqury"

mkdir -p logs/Merqury

merqury.sh "$MERYL" "$FASTA_hap1" Merqury

FALSE_DUPLICATIONS=/home/lgbio/programas/merqury/eval/false_duplications.sh

for f in Merqury/*.spectra-cn.hist; do
    bash $FALSE_DUPLICATIONS $f > $f.false_duplication.tsv
done

# ============================================================
# 4. TELOSCOPE
# ============================================================
echo "4. Rodando Teloscope"

set +u

source "$(conda info --base)/etc/profile.d/conda.sh"

conda activate /media/lgbio-nas1/lcorvalan/conda_envs/teloscope

set -u

# Confira com 'teloscope --help' se o FASTA é posicional ou -f,
# e se os motivos abaixo são os desejados.

teloscope "$FASTA_hap1" \
    -c CCCTAAA \
    -p CCCTAAA,AAACCCT,TTTAGGG \
    -o Teloscope_hap1 \
    -w 25000 -s 25000 \
    -r --plot-report

set +u

conda deactivate

set -u

echo

echo "QC concluído. Resultados em: $OUTDIR"
