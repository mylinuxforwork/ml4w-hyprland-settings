#!/bin/bash

# Determine paths (supports local dev or installed user path)
if [ -f "./lib/hyprland_schema.json" ]; then
    SHARE_DIR="$(pwd)/lib"
else
    SHARE_DIR="$HOME/.local/share/ml4w-hyprland-settings"
fi

SCHEMA_FILE="$SHARE_DIR/hyprland_schema.json"
CACHE_DIR="$HOME/.cache/ml4w-hyprland-settings"
OUTPUT_FILE="$CACHE_DIR/current_state.json"
LOG_FILE="$CACHE_DIR/hydrate.log"

# Ensure cache directory exists
mkdir -p "$CACHE_DIR"

echo "--- Starting Hydration ---" > "$LOG_FILE"
echo "{}" > "$OUTPUT_FILE"

categories=$(jq -r 'keys[]' "$SCHEMA_FILE" 2>>"$LOG_FILE")

for cat in $categories; do
    tmp=$(jq --arg cat "$cat" '.[$cat] = {}' "$OUTPUT_FILE")
    echo "$tmp" > "$OUTPUT_FILE"

    variables=$(jq -r ".[ \"$cat\" ] | keys[]" "$SCHEMA_FILE")
    
    for var in $variables; do
        type=$(jq -r ".[ \"$cat\" ][ \"$var\" ].type" "$SCHEMA_FILE")
        
        echo "Processing: $cat : $var (Type: $type)" >> "$LOG_FILE"
        hypr_out=$(hyprctl getoption "$cat:$var" -j 2>>"$LOG_FILE")
        
        if [ -z "$hypr_out" ]; then 
            echo "  -> Failed: Empty output" >> "$LOG_FILE"
            continue
        fi
        
        if ! echo "$hypr_out" | jq -e . >/dev/null 2>&1; then
            echo "  -> Failed: Invalid JSON" >> "$LOG_FILE"
            continue
        fi
        
        if [ "$type" == "int" ]; then
            val=$(echo "$hypr_out" | jq '.int')
        elif [ "$type" == "float" ]; then
            val=$(echo "$hypr_out" | jq '.float')
        elif [ "$type" == "str" ]; then
            val=$(echo "$hypr_out" | jq -r '.str')
        elif [ "$type" == "bool" ]; then
            val=$(echo "$hypr_out" | jq '.int')
            if [ "$val" == "1" ]; then val="true"; else val="false"; fi
        fi
        
        if [ -z "$val" ] || [ "$val" == "null" ]; then
            if [ "$type" == "str" ]; then val="[[EMPTY]]"; else val=0; fi
        fi
        
        if [ "$type" == "str" ]; then
            tmp=$(jq --arg cat "$cat" --arg var "$var" --arg val "$val" '.[$cat][$var] = $val' "$OUTPUT_FILE")
        else
            tmp=$(jq --arg cat "$cat" --arg var "$var" --argjson val "$val" '.[$cat][$var] = $val' "$OUTPUT_FILE")
        fi
        echo "$tmp" > "$OUTPUT_FILE"
    done
done