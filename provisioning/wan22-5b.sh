
#!/usr/bin/env bash

set -euo pipefail

WORKSPACE="${WORKSPACE:-/workspace}"
COMFYUI_DIR="${WORKSPACE}/ComfyUI"
MODEL_DIR="${COMFYUI_DIR}/models"
LOG_DIR="${WORKSPACE}/logs"

mkdir -p "$LOG_DIR"

exec > >(tee -a "$LOG_DIR/la-provisioning.log") 2>&1

echo "================================================"
echo " Loving Allah Animation Studio"
echo " Wan 2.2 5B - Provisioning v1.0"
echo " Started: $(date -u)"
echo "================================================"

if [[ ! -f "$COMFYUI_DIR/main.py" ]]; then
    echo "ERROR: ComfyUI installation not found."
    echo "Expected: $COMFYUI_DIR"
    exit 1
fi

WAN22="https://huggingface.co/Comfy-Org/Wan-2.2/resolve/main/split_files"
WAN21="https://huggingface.co/Comfy-Org/Wan-2.1/resolve/main/split_files"

verify_model() {
    local file="$1"
    local checksum="$2"

    [[ -f "$file" ]] &&
        printf '%s  %s\n' "$checksum" "$file" |
        sha256sum --check --status
}

download_model() {
    local url="$1"
    local destination="$2"
    local checksum="$3"
    local partial="${destination}.part"

    mkdir -p "$(dirname "$destination")"

    echo ""
    echo "Model: $(basename "$destination")"

    # Skip existing, verified models.
    if verify_model "$destination" "$checksum"; then
        echo "Already installed and verified."
        return 0
    fi

    # Do not overwrite an unexpected or corrupted file.
    if [[ -e "$destination" ]]; then
        echo "ERROR: Existing file failed verification."
        echo "Inspect or rename: $destination"
        return 1
    fi

    # Recover an already completed partial download.
    if verify_model "$partial" "$checksum"; then
        mv "$partial" "$destination"
        echo "Recovered completed download."
        return 0
    fi

    echo "Downloading model..."

    curl --fail \
        --location \
        --retry 3 \
        --retry-delay 5 \
        --connect-timeout 30 \
        --continue-at - \
        --output "$partial" \
        "$url"

    echo "Verifying SHA-256 checksum..."

    if ! verify_model "$partial" "$checksum"; then
        echo "ERROR: Model verification failed."
        echo "Inspect partial file: $partial"
        return 1
    fi

    mv "$partial" "$destination"

    echo "Download and verification completed."
}

echo "Checking available disk space..."
df -h "$WORKSPACE"

# 1. Wan 2.2 5B diffusion model
download_model \
    "$WAN22/diffusion_models/wan2.2_ti2v_5B_fp16.safetensors" \
    "$MODEL_DIR/diffusion_models/wan2.2_ti2v_5B_fp16.safetensors" \
    "456f901338bd9eadbded3828b819109a9b68e8a525ca5cf8d0049a69fcfeca1e"

# 2. UMT5 XXL FP8 text encoder
download_model \
    "$WAN21/text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors" \
    "$MODEL_DIR/text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors" \
    "c3355d30191f1f066b26d93fba017ae9809dce6c627dda5f6a66eaa651204f68"

# 3. Wan 2.2 VAE
download_model \
    "$WAN22/vae/wan2.2_vae.safetensors" \
    "$MODEL_DIR/vae/wan2.2_vae.safetensors" \
    "e40321bd36b9709991dae2530eb4ac303dd168276980d3e9bc4b6e2b75fed156"

echo ""
echo "================================================"
echo " PROVISIONING COMPLETED SUCCESSFULLY"
echo " Finished: $(date -u)"
echo "================================================"

du -sh "$MODEL_DIR"

touch "$WORKSPACE/.la-wan22-5b-ready"
