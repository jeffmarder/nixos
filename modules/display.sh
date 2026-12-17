command=$(kscreen-doctor --json | jq -r --argjson rule "$DISPLAY_RULE" '
  select($rule.connector != null or $rule.resolution != null)
  | [.outputs[]
   | select(.connected and .enabled != false)
   | select($rule.connector == null or .name == $rule.connector)
   | .currentModeId as $mode
   | select($rule.resolution == null or any(.modes[]?;
       .id == $mode and "\(.size.width)x\(.size.height)" == $rule.resolution))]
  | select(length == 1)
  | .[0] | select(.scale != $rule.scale)
  | "output.\(.name).scale.\($rule.scale)"
')
if [[ -n "$command" ]]; then
  kscreen-doctor "$command"
fi
