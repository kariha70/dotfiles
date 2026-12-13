# shellcheck shell=bash
# Group selection is shared by the bootstrap, standalone installer and doctor.
omarchy_group() {
    local group
    for group in "${OMARCHY_SELECTED_GROUPS[@]}"; do
        [[ $group == "$1" ]] && return 0
    done
    return 1
}

omarchy_options() {
    local group env agent
    read -r -a OMARCHY_SELECTED_GROUPS <<<"${OMARCHY_GROUPS-terminal development kubernetes ai azure}"
    for group in "${OMARCHY_SELECTED_GROUPS[@]}"; do
        case "$group" in
            terminal|development|kubernetes|ai|azure) ;;
            *) echo "Unknown Omarchy group: $group" >&2; return 1 ;;
        esac
    done
    read -r -a OMARCHY_AGENTS <<<"${OMARCHY_AI_CLIS-claude codex copilot}"
    for agent in "${OMARCHY_AGENTS[@]}"; do
        if [[ ! $agent =~ ^[[:alnum:]][[:alnum:]_-]*$ ]]; then
            echo "Invalid OMARCHY_AI_CLIS entry: $agent" >&2
            return 1
        fi
    done
    # Only route mise-backed installers here. Rust has a separate verified step.
    read -r -a OMARCHY_RUNTIMES <<<"${OMARCHY_DEV_ENVS-go bun}"
    for env in "${OMARCHY_RUNTIMES[@]}"; do
        case "$env" in
            go|bun|node|deno|python|java|dotnet) ;;
            *) echo "Unsupported OMARCHY_DEV_ENVS entry: $env (use the separate Rust step for rust)." >&2; return 1 ;;
        esac
    done
}
