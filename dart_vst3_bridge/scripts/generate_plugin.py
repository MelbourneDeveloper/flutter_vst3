#!/usr/bin/env python3
import sys
import os
import re
from pathlib import Path

def generate_plugin_files(plugin_dir, dart_file, plugin_name):
    """Generate C++ VST3 plugin files from templates or fix existing ones"""
    
    script_dir = Path(__file__).parent
    template_dir = script_dir.parent / "native" / "templates"
    plugin_path = Path(plugin_dir)
    generated_dir = plugin_path / "generated"
    
    # Create generated directory
    generated_dir.mkdir(exist_ok=True)
    
    # Create plugin class name (CamelCase)
    plugin_class = plugin_name.title().replace('_', '')
    
    # Prepare all replacements
    replacements = {
        "{{PLUGIN_NAME}}": plugin_name,
        "{{PLUGIN_NAME_UPPER}}": plugin_name.upper(),
        "{{PLUGIN_NAME_CAMEL}}": plugin_class,
        "{{PLUGIN_CLASS_NAME}}": plugin_class,
        "{{PLUGIN_ID}}": plugin_name,
        "{{PARAMETER_INITIALIZATION}}": "        // No parameters",
        "{{PARAM_COUNT}}": "0",
        "{{PARAM_STRING_CONVERSION}}": "        // No parameters to convert",
        "{{PARAM_VALUE_CONVERSION}}": "        // No parameters to convert",
        "{{PROCESS_PARAMETERS}}": "        // No parameters to process",
        "{{PARAMETER_STATE_SAVE}}": "",
        "{{PARAMETER_STATE_LOAD}}": "",
        "{{PARAMETER_VARIABLES}}": "    double sampleRate = 44100.0;",
        "{{PARAMETER_DEFAULTS}}": "        // Initialize with defaults",
        "{{PARAMETER_PROCESSING}}": "        // No parameter changes to process",
        "{{PARAMETER_STATE_READ}}": "        // No parameters to read",
        "{{PARAMETER_STATE_WRITE}}": "        // No parameters to write"
    }
    
    # Generate each file from template or fix existing
    templates = [
        ("plugin_controller.cpp.template", f"{plugin_name}_controller.cpp"),
        ("plugin_processor.cpp.template", f"{plugin_name}_processor.cpp"),
        ("plugin_factory.cpp.template", f"{plugin_name}_factory.cpp")
    ]
    
    for template_file, output_file in templates:
        output_path = generated_dir / output_file
        
        # Check if file already exists and needs fixing
        if output_path.exists():
            with open(output_path, 'r') as f:
                content = f.read()
            
            # Check if it has unresolved templates
            if "{{" in content:
                print(f"Fixing placeholders in: {output_file}")
                for old, new in replacements.items():
                    content = content.replace(old, new)
                
                with open(output_path, 'w') as f:
                    f.write(content)
                print(f"Fixed: {output_file}")
            else:
                print(f"Keeping existing: {output_file}")
        else:
            # Generate from template
            template_path = template_dir / template_file
            if not template_path.exists():
                print(f"Warning: Template not found: {template_path}")
                continue
            
            with open(template_path, 'r') as f:
                content = f.read()
            
            # Replace all placeholders
            for old, new in replacements.items():
                content = content.replace(old, new)
            
            with open(output_path, 'w') as f:
                f.write(content)
            
            print(f"Generated: {output_file}")
    
    return 0

if __name__ == "__main__":
    if len(sys.argv) != 4:
        print("Usage: generate_plugin.py <plugin_dir> <dart_file> <plugin_name>")
        sys.exit(1)
    
    result = generate_plugin_files(sys.argv[1], sys.argv[2], sys.argv[3])
    sys.exit(result)