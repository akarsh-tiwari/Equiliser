package com.equiliser.dsp.ui.components

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import com.equiliser.dsp.ui.theme.AppIcons
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.equiliser.dsp.model.EqPreset
import com.equiliser.dsp.ui.theme.AccentCoralRed
import com.equiliser.dsp.ui.theme.AccentCyan
import com.equiliser.dsp.ui.theme.AccentEmerald
import com.equiliser.dsp.ui.theme.AmoledBorderSubtle
import com.equiliser.dsp.ui.theme.AmoledCardSurface
import com.equiliser.dsp.ui.theme.AmoledElevatedSurface
import com.equiliser.dsp.ui.theme.TextMuted
import com.equiliser.dsp.ui.theme.TextPrimary
import com.equiliser.dsp.ui.theme.TextSecondary

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun PresetManagerSheet(
    allPresets: List<EqPreset>,
    activePresetId: String,
    onDismiss: () -> Unit,
    onSelectPreset: (String) -> Unit,
    onOpenSaveNewDialog: () -> Unit,
    onRenamePreset: (EqPreset) -> Unit,
    onDuplicatePreset: (String) -> Unit,
    onDeletePreset: (String) -> Unit,
    onPickAutoEqFile: () -> Unit,
    onOpenPasteAutoEqDialog: () -> Unit,
    onExportBackupJson: () -> Unit,
    onImportBackupJson: () -> Unit,
    onCopyGraphicEqString: () -> String
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    var filterTab by remember { mutableIntStateOf(0) } // 0 = All, 1 = Built-In, 2 = Custom/Imported
    val context = LocalContext.current

    val displayedPresets = remember(allPresets, filterTab) {
        when (filterTab) {
            1 -> allPresets.filter { it.isBuiltIn }
            2 -> allPresets.filter { !it.isBuiltIn }
            else -> allPresets
        }
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = AmoledCardSurface,
        contentColor = TextPrimary
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp)
                .padding(bottom = 24.dp)
        ) {
            Text(
                text = "Audiophile Presets & AutoEQ Manager",
                style = MaterialTheme.typography.titleMedium,
                color = TextPrimary,
                fontWeight = FontWeight.Bold
            )
            Spacer(modifier = Modifier.height(4.dp))
            Text(
                text = "Selected preset automatically binds to your active output device profile.",
                style = MaterialTheme.typography.labelSmall,
                color = TextMuted
            )

            Spacer(modifier = Modifier.height(10.dp))

            // Import / Export / Save Toolbar
            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                OutlinedButton(
                    onClick = onOpenSaveNewDialog,
                    border = BorderStroke(1.dp, AccentCyan.copy(alpha = 0.6f))
                ) {
                    Icon(AppIcons.Add, contentDescription = null, tint = AccentCyan, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Save Custom", style = MaterialTheme.typography.labelMedium, color = AccentCyan)
                }

                OutlinedButton(
                    onClick = onPickAutoEqFile,
                    border = BorderStroke(1.dp, AccentEmerald.copy(alpha = 0.6f))
                ) {
                    Icon(AppIcons.FileUpload, contentDescription = null, tint = AccentEmerald, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Import AutoEQ .txt", style = MaterialTheme.typography.labelMedium, color = AccentEmerald)
                }

                OutlinedButton(
                    onClick = onOpenPasteAutoEqDialog,
                    border = BorderStroke(1.dp, AmoledBorderSubtle)
                ) {
                    Text("Paste GraphicEQ", style = MaterialTheme.typography.labelMedium, color = TextSecondary)
                }

                OutlinedButton(
                    onClick = onExportBackupJson,
                    border = BorderStroke(1.dp, AmoledBorderSubtle)
                ) {
                    Icon(AppIcons.FileDownload, contentDescription = null, tint = TextSecondary, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("JSON Backup", style = MaterialTheme.typography.labelMedium, color = TextSecondary)
                }

                OutlinedButton(
                    onClick = onImportBackupJson,
                    border = BorderStroke(1.dp, AmoledBorderSubtle)
                ) {
                    Text("Restore JSON", style = MaterialTheme.typography.labelMedium, color = TextSecondary)
                }

                OutlinedButton(
                    onClick = {
                        val txt = onCopyGraphicEqString()
                        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                        cm.setPrimaryClip(ClipData.newPlainText("GraphicEQ", txt))
                    },
                    border = BorderStroke(1.dp, AmoledBorderSubtle)
                ) {
                    Icon(AppIcons.ContentCopy, contentDescription = null, tint = TextSecondary, modifier = Modifier.size(15.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Copy GraphicEQ", style = MaterialTheme.typography.labelMedium, color = TextSecondary)
                }
            }

            Spacer(modifier = Modifier.height(10.dp))

            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf(
                    0 to "All (${allPresets.size})",
                    1 to "Built-In (${allPresets.count { it.isBuiltIn }})",
                    2 to "Custom (${allPresets.count { !it.isBuiltIn }})"
                ).forEach { (idx, title) ->
                    val sel = filterTab == idx
                    FilterChip(
                        selected = sel,
                        onClick = { filterTab = idx },
                        label = { Text(title, style = MaterialTheme.typography.labelSmall) },
                        colors = FilterChipDefaults.filterChipColors(
                            selectedContainerColor = AccentCyan.copy(alpha = 0.16f),
                            selectedLabelColor = AccentCyan,
                            containerColor = Color.Black,
                            labelColor = TextSecondary
                        )
                    )
                }
            }

            Spacer(modifier = Modifier.height(8.dp))

            LazyColumn(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(max = 400.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                items(displayedPresets, key = { it.id }) { preset ->
                    val isSelected = preset.id == activePresetId
                    Surface(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable {
                                onSelectPreset(preset.id)
                                onDismiss()
                            },
                        color = if (isSelected) AmoledElevatedSurface else Color.Black,
                        shape = RoundedCornerShape(14.dp),
                        border = BorderStroke(
                            width = 1.dp,
                            color = if (isSelected) AccentCyan else AmoledBorderSubtle
                        )
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(12.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    if (isSelected) {
                                        Icon(
                                            imageVector = AppIcons.Check,
                                            contentDescription = null,
                                            tint = AccentCyan,
                                            modifier = Modifier.size(16.dp)
                                        )
                                        Spacer(Modifier.width(5.dp))
                                    }
                                    Text(
                                        text = preset.name,
                                        style = MaterialTheme.typography.bodyMedium,
                                        color = if (isSelected) AccentCyan else TextPrimary,
                                        fontWeight = FontWeight.SemiBold
                                    )
                                }
                                Spacer(Modifier.height(2.dp))
                                Text(
                                    text = preset.subtitle,
                                    style = MaterialTheme.typography.labelSmall,
                                    color = TextMuted
                                )
                            }

                            Row(verticalAlignment = Alignment.CenterVertically) {
                                IconButton(onClick = { onDuplicatePreset(preset.id) }) {
                                    Icon(
                                        imageVector = AppIcons.ContentCopy,
                                        contentDescription = "Duplicate",
                                        tint = TextSecondary,
                                        modifier = Modifier.size(18.dp)
                                    )
                                }
                                if (!preset.isBuiltIn) {
                                    IconButton(onClick = { onRenamePreset(preset) }) {
                                        Icon(
                                            imageVector = AppIcons.Edit,
                                            contentDescription = "Rename",
                                            tint = AccentCyan,
                                            modifier = Modifier.size(18.dp)
                                        )
                                    }
                                    IconButton(onClick = { onDeletePreset(preset.id) }) {
                                        Icon(
                                            imageVector = AppIcons.DeleteOutline,
                                            contentDescription = "Delete",
                                            tint = AccentCoralRed,
                                            modifier = Modifier.size(18.dp)
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun SaveOrRenamePresetDialog(
    title: String,
    initialName: String,
    confirmText: String,
    onDismiss: () -> Unit,
    onConfirm: (String) -> Unit
) {
    var name by remember(initialName) { mutableStateOf(initialName) }

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = AmoledCardSurface,
        title = {
            Text(text = title, color = TextPrimary, style = MaterialTheme.typography.titleMedium)
        },
        text = {
            OutlinedTextField(
                value = name,
                onValueChange = { name = it },
                label = { Text("Preset Name") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
        },
        confirmButton = {
            Button(
                onClick = {
                    if (name.isNotBlank()) {
                        onConfirm(name.trim())
                        onDismiss()
                    }
                },
                colors = ButtonDefaults.buttonColors(containerColor = AccentCyan, contentColor = Color.Black)
            ) {
                Text(confirmText, fontWeight = FontWeight.Bold)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("Cancel", color = TextSecondary)
            }
        }
    )
}

@Composable
fun PasteAutoEqDialog(
    onDismiss: () -> Unit,
    onImport: (name: String, content: String) -> Unit
) {
    var presetName by remember { mutableStateOf("AutoEQ Headphone Profile") }
    var eqText by remember {
        mutableStateOf("GraphicEQ: 31 3.5; 62 3.0; 125 0.5; 250 -1.5; 500 -0.5; 1000 0.8; 2000 2.6; 4000 2.8; 8000 1.2; 16000 1.8")
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = AmoledCardSurface,
        title = {
            Text(
                text = "Import AutoEQ (.txt / GraphicEQ)",
                color = TextPrimary,
                style = MaterialTheme.typography.titleMedium
            )
        },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text(
                    text = "Paste any 10-band or 127-band 'GraphicEQ:' curve or Parametric APO filter list from jaakkopasanen/AutoEq:",
                    style = MaterialTheme.typography.labelSmall,
                    color = TextSecondary
                )
                OutlinedTextField(
                    value = presetName,
                    onValueChange = { presetName = it },
                    label = { Text("Profile Name") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedTextField(
                    value = eqText,
                    onValueChange = { eqText = it },
                    label = { Text("GraphicEQ: or Filter lines") },
                    minLines = 4,
                    maxLines = 7,
                    modifier = Modifier.fillMaxWidth()
                )
            }
        },
        confirmButton = {
            Button(
                onClick = {
                    if (eqText.isNotBlank()) {
                        onImport(presetName.trim().ifEmpty { "AutoEQ Import" }, eqText)
                        onDismiss()
                    }
                },
                colors = ButtonDefaults.buttonColors(containerColor = AccentEmerald, contentColor = Color.Black)
            ) {
                Text("Import Curve", fontWeight = FontWeight.Bold)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("Cancel", color = TextSecondary)
            }
        }
    )
}
