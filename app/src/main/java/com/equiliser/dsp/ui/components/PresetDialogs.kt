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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.material3.AlertDialog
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
import com.equiliser.dsp.preset.AutoEqDatabase
import com.equiliser.dsp.ui.theme.AccentAmber
import com.equiliser.dsp.ui.theme.AccentCoralRed
import com.equiliser.dsp.ui.theme.AccentEmerald
import com.equiliser.dsp.ui.theme.AppIcons
import com.equiliser.dsp.ui.theme.LocalEquiliserTokens
import java.util.Locale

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
    onOpenAutoEqCatalog: () -> Unit,
    onPickAutoEqFile: () -> Unit,
    onOpenPasteAutoEqDialog: () -> Unit,
    onExportBackupJson: () -> Unit,
    onImportBackupJson: () -> Unit,
    onCopyGraphicEqString: () -> String
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val tokens = LocalEquiliserTokens.current
    var filterTab by remember { mutableIntStateOf(0) }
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
        containerColor = tokens.cardSurface,
        contentColor = tokens.textPrimary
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
                color = tokens.textPrimary,
                fontWeight = FontWeight.Bold
            )
            Spacer(modifier = Modifier.height(4.dp))
            Text(
                text = "Selected preset automatically binds to your active output device profile.",
                style = MaterialTheme.typography.labelSmall,
                color = tokens.textMuted
            )

            Spacer(modifier = Modifier.height(10.dp))

            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                OutlinedButton(
                    onClick = onOpenAutoEqCatalog,
                    border = BorderStroke(1.dp, AccentAmber.copy(alpha = 0.7f))
                ) {
                    Icon(AppIcons.Headphones, contentDescription = null, tint = AccentAmber, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Headphone AutoEQ (32)", style = MaterialTheme.typography.labelMedium, color = AccentAmber)
                }

                OutlinedButton(
                    onClick = onOpenSaveNewDialog,
                    border = BorderStroke(1.dp, tokens.accentPrimary.copy(alpha = 0.6f))
                ) {
                    Icon(AppIcons.Add, contentDescription = null, tint = tokens.accentPrimary, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Save Custom", style = MaterialTheme.typography.labelMedium, color = tokens.accentPrimary)
                }

                OutlinedButton(
                    onClick = onPickAutoEqFile,
                    border = BorderStroke(1.dp, tokens.accentSecondary.copy(alpha = 0.6f))
                ) {
                    Icon(AppIcons.FileUpload, contentDescription = null, tint = tokens.accentSecondary, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Import AutoEQ .txt", style = MaterialTheme.typography.labelMedium, color = tokens.accentSecondary)
                }

                OutlinedButton(
                    onClick = onOpenPasteAutoEqDialog,
                    border = BorderStroke(1.dp, tokens.borderSubtle)
                ) {
                    Text("Paste GraphicEQ", style = MaterialTheme.typography.labelMedium, color = tokens.textSecondary)
                }

                OutlinedButton(
                    onClick = onExportBackupJson,
                    border = BorderStroke(1.dp, tokens.borderSubtle)
                ) {
                    Icon(AppIcons.FileDownload, contentDescription = null, tint = tokens.textSecondary, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("JSON Backup", style = MaterialTheme.typography.labelMedium, color = tokens.textSecondary)
                }

                OutlinedButton(
                    onClick = onImportBackupJson,
                    border = BorderStroke(1.dp, tokens.borderSubtle)
                ) {
                    Text("Restore JSON", style = MaterialTheme.typography.labelMedium, color = tokens.textSecondary)
                }

                OutlinedButton(
                    onClick = {
                        val txt = onCopyGraphicEqString()
                        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                        cm.setPrimaryClip(ClipData.newPlainText("GraphicEQ", txt))
                    },
                    border = BorderStroke(1.dp, tokens.borderSubtle)
                ) {
                    Icon(AppIcons.ContentCopy, contentDescription = null, tint = tokens.textSecondary, modifier = Modifier.size(15.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Copy GraphicEQ", style = MaterialTheme.typography.labelMedium, color = tokens.textSecondary)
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
                            selectedContainerColor = tokens.accentPrimary.copy(alpha = 0.16f),
                            selectedLabelColor = tokens.accentPrimary,
                            containerColor = tokens.elevatedSurface,
                            labelColor = tokens.textSecondary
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
                        color = if (isSelected) tokens.elevatedSurface else tokens.cardSurface,
                        shape = RoundedCornerShape(14.dp),
                        border = BorderStroke(
                            width = 1.dp,
                            color = if (isSelected) tokens.accentPrimary else tokens.borderSubtle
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
                                            tint = tokens.accentPrimary,
                                            modifier = Modifier.size(16.dp)
                                        )
                                        Spacer(Modifier.width(5.dp))
                                    }
                                    Text(
                                        text = preset.name,
                                        style = MaterialTheme.typography.bodyMedium,
                                        color = if (isSelected) tokens.accentPrimary else tokens.textPrimary,
                                        fontWeight = FontWeight.SemiBold
                                    )
                                }
                                Spacer(Modifier.height(2.dp))
                                Text(
                                    text = preset.subtitle,
                                    style = MaterialTheme.typography.labelSmall,
                                    color = tokens.textMuted
                                )
                            }

                            Row(verticalAlignment = Alignment.CenterVertically) {
                                IconButton(onClick = { onDuplicatePreset(preset.id) }) {
                                    Icon(
                                        imageVector = AppIcons.ContentCopy,
                                        contentDescription = "Duplicate",
                                        tint = tokens.textSecondary,
                                        modifier = Modifier.size(18.dp)
                                    )
                                }
                                if (!preset.isBuiltIn) {
                                    IconButton(onClick = { onRenamePreset(preset) }) {
                                        Icon(
                                            imageVector = AppIcons.Edit,
                                            contentDescription = "Rename",
                                            tint = tokens.accentPrimary,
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

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AutoEqCatalogSheet(
    activeProfileId: String?,
    onDismiss: () -> Unit,
    onSelectProfile: (String?) -> Unit
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val tokens = LocalEquiliserTokens.current
    var query by remember { mutableStateOf("") }
    var categoryFilter by remember { mutableStateOf("All") }

    val results = remember(query, categoryFilter) {
        val searched = AutoEqDatabase.search(query)
        if (categoryFilter == "All") searched
        else searched.filter { it.category.equals(categoryFilter, ignoreCase = true) }
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = tokens.cardSurface,
        contentColor = tokens.textPrimary
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp)
                .padding(bottom = 24.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "AutoEQ Headphone Calibration (32)",
                        style = MaterialTheme.typography.titleMedium,
                        color = tokens.textPrimary,
                        fontWeight = FontWeight.Bold
                    )
                    Text(
                        text = "Applied in series before your creative 10-band EQ & remembered per device.",
                        style = MaterialTheme.typography.labelSmall,
                        color = tokens.textMuted
                    )
                }
                if (activeProfileId != null) {
                    TextButton(onClick = {
                        onSelectProfile(null)
                        onDismiss()
                    }) {
                        Text("Bypass", color = AccentCoralRed, style = MaterialTheme.typography.labelMedium)
                    }
                }
            }

            Spacer(modifier = Modifier.height(10.dp))

            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                label = { Text("Search Apple, Sony, Bose, Sennheiser, Samsung, IEM...") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )

            Spacer(modifier = Modifier.height(8.dp))

            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                listOf("All", "TWS", "Over-Ear", "IEM", "In-Ear").forEach { cat ->
                    val sel = categoryFilter == cat
                    FilterChip(
                        selected = sel,
                        onClick = { categoryFilter = cat },
                        label = { Text(cat, style = MaterialTheme.typography.labelSmall) },
                        colors = FilterChipDefaults.filterChipColors(
                            selectedContainerColor = AccentAmber.copy(alpha = 0.2f),
                            selectedLabelColor = AccentAmber,
                            containerColor = tokens.elevatedSurface,
                            labelColor = tokens.textSecondary
                        )
                    )
                }
            }

            Spacer(modifier = Modifier.height(8.dp))

            LazyColumn(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(max = 420.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                items(results, key = { it.id }) { profile ->
                    val isSelected = profile.id == activeProfileId
                    Surface(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable {
                                onSelectProfile(profile.id)
                                onDismiss()
                            },
                        color = if (isSelected) tokens.elevatedSurface else tokens.cardSurface,
                        shape = RoundedCornerShape(14.dp),
                        border = BorderStroke(
                            width = 1.dp,
                            color = if (isSelected) AccentAmber else tokens.borderSubtle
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
                                            tint = AccentAmber,
                                            modifier = Modifier.size(16.dp)
                                        )
                                        Spacer(Modifier.width(5.dp))
                                    }
                                    Text(
                                        text = "${profile.brand} ${profile.model}",
                                        style = MaterialTheme.typography.bodyMedium,
                                        color = if (isSelected) AccentAmber else tokens.textPrimary,
                                        fontWeight = FontWeight.SemiBold
                                    )
                                }
                                Spacer(Modifier.height(2.dp))
                                Text(
                                    text = "${profile.category} • Preamp ${String.format(Locale.US, "%+.1f dB", profile.preampDb)} • Harman 10-Band Curve",
                                    style = MaterialTheme.typography.labelSmall,
                                    color = tokens.textMuted
                                )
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
    val tokens = LocalEquiliserTokens.current
    var name by remember(initialName) { mutableStateOf(initialName) }

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = tokens.cardSurface,
        title = {
            Text(text = title, color = tokens.textPrimary, style = MaterialTheme.typography.titleMedium)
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
                colors = ButtonDefaults.buttonColors(
                    containerColor = tokens.accentPrimary,
                    contentColor = if (tokens.isLight) Color.White else Color.Black
                )
            ) {
                Text(confirmText, fontWeight = FontWeight.Bold)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("Cancel", color = tokens.textSecondary)
            }
        }
    )
}

@Composable
fun PasteAutoEqDialog(
    onDismiss: () -> Unit,
    onImport: (name: String, content: String) -> Unit
) {
    val tokens = LocalEquiliserTokens.current
    var presetName by remember { mutableStateOf("AutoEQ Headphone Profile") }
    var eqText by remember {
        mutableStateOf("GraphicEQ: 31 3.5; 62 3.0; 125 0.5; 250 -1.5; 500 -0.5; 1000 0.8; 2000 2.6; 4000 2.8; 8000 1.2; 16000 1.8")
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = tokens.cardSurface,
        title = {
            Text(
                text = "Import AutoEQ (.txt / GraphicEQ)",
                color = tokens.textPrimary,
                style = MaterialTheme.typography.titleMedium
            )
        },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text(
                    text = "Paste any 10-band or 127-band 'GraphicEQ:' curve or Parametric filter list from AutoEq:",
                    style = MaterialTheme.typography.labelSmall,
                    color = tokens.textSecondary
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
                colors = ButtonDefaults.buttonColors(
                    containerColor = tokens.accentSecondary,
                    contentColor = if (tokens.isLight) Color.White else Color.Black
                )
            ) {
                Text("Import Curve", fontWeight = FontWeight.Bold)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("Cancel", color = tokens.textSecondary)
            }
        }
    )
}

private data class QuickGuideTopic(
    val badge: String,
    val title: String,
    val summary: String,
    val tip: String,
    val isPrivacy: Boolean = false
)

@Composable
fun QuickGuideDialog(
    onGotIt: () -> Unit
) {
    val tokens = LocalEquiliserTokens.current
    var expandedIndex by remember { mutableIntStateOf(0) }

    val topics = remember {
        listOf(
            QuickGuideTopic(
                badge = "01",
                title = "Smart Auto Preset Mode",
                summary = "Real-time 8-genre spectral matching across Sub-Bass 808, Club EDM, Rock/Metal, Podcast, Acoustic, Bollywood, Lo-Fi, and Cinema.",
                tip = "Tap 'Smart Auto-Adaptive' in Presets. Uses de-biased 5-band FFT + crest features with 2-tick dwell hysteresis so it locks onto your music without rapid flipping."
            ),
            QuickGuideTopic(
                badge = "02",
                title = "3D Binaural Surround & 8D Orbit",
                summary = "Head-related spatial room staging and smooth 360-degree L/R orbital panning.",
                tip = "Open Spatial & Dynamics to tune Binaural Room Size, Surround Intensity, or toggle 8D Orbit with adjustable speed and depth."
            ),
            QuickGuideTopic(
                badge = "03",
                title = "Sub-Bass Punch & Fidelity Exciter",
                summary = "Tight <80 Hz transient slam without vocal mud, paired with crisp upper-harmonic air and presence.",
                tip = "Dial Sub-Bass Punch for kick weight and Fidelity Exciter to restore sparkle on compressed streams."
            ),
            QuickGuideTopic(
                badge = "04",
                title = "Night Mode",
                summary = "Equal-loudness Fletcher-Munson contour with gentle multi-band compression for late-night listening.",
                tip = "Keeps whispers audible and tames sudden explosions at low volume without waking anyone."
            ),
            QuickGuideTopic(
                badge = "05",
                title = "AutoEQ Headphone Profiles",
                summary = "32+ built-in Harman-target headphone curves plus custom .txt / GraphicEQ import and per-device memory.",
                tip = "Tap 'AutoEQ' in the Preset card to match your exact headphones or import any AutoEq file."
            ),
            QuickGuideTopic(
                badge = "06",
                title = "Per-App / Dynamics & Limiter",
                summary = "Global Mix or per-app audio session DSP, 4-band Multi-Band Compressor, and -0.1 dBFS brickwall limiter.",
                tip = "Auto-Preamp + Limiter prevent digital clipping even with heavy +7.5 dB sub-bass boosts."
            ),
            QuickGuideTopic(
                badge = "07",
                title = "Reactive Edge Glow",
                summary = "4-sided bass, vocal, or full-spectrum screen-edge lighting inside Equiliser Pro or over other apps.",
                tip = "Customize thickness, corner radius, glow blur, and 3-stop or bass-vs-vocal split colors."
            ),
            QuickGuideTopic(
                badge = "100% LOCAL",
                title = "On-Device Privacy Guarantee",
                summary = "Zero microphone voice recording, zero audio saved to disk, and zero network telemetry.",
                tip = "Equiliser Pro does not even request the INTERNET permission. All FFT visualization and DSP run 100% locally on your device.",
                isPrivacy = true
            )
        )
    }

    Dialog(
        onDismissRequest = onGotIt,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Surface(
            modifier = Modifier
                .fillMaxWidth(0.93f)
                .heightIn(max = 640.dp),
            color = tokens.cardSurface,
            shape = RoundedCornerShape(22.dp),
            border = BorderStroke(1.dp, tokens.accentPrimary.copy(alpha = 0.45f))
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(18.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "WELCOME TO EQUILISER PRO",
                            style = MaterialTheme.typography.labelSmall,
                            color = tokens.accentPrimary,
                            fontWeight = FontWeight.Bold
                        )
                        Text(
                            text = "Interactive Quick Guide",
                            style = MaterialTheme.typography.titleLarge,
                            color = tokens.textPrimary,
                            fontWeight = FontWeight.Bold
                        )
                    }
                    Surface(
                        color = AccentEmerald.copy(alpha = 0.14f),
                        shape = RoundedCornerShape(50),
                        border = BorderStroke(1.dp, AccentEmerald.copy(alpha = 0.55f))
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 9.dp, vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(
                                imageVector = AppIcons.Shield,
                                contentDescription = null,
                                tint = AccentEmerald,
                                modifier = Modifier.size(13.dp)
                            )
                            Spacer(Modifier.width(4.dp))
                            Text(
                                text = "100% Local",
                                style = MaterialTheme.typography.labelSmall,
                                color = AccentEmerald,
                                fontWeight = FontWeight.Bold
                            )
                        }
                    }
                }

                Spacer(modifier = Modifier.height(6.dp))
                Text(
                    text = "Tap any feature below to inspect tips. Re-open anytime via ? Quick Guide in the top bar.",
                    style = MaterialTheme.typography.labelSmall,
                    color = tokens.textSecondary
                )

                Spacer(modifier = Modifier.height(10.dp))

                Column(
                    modifier = Modifier
                        .weight(1f, fill = false)
                        .verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    topics.forEachIndexed { idx, topic ->
                        val isExpanded = expandedIndex == idx
                        val accent = if (topic.isPrivacy) AccentEmerald else tokens.accentPrimary
                        Surface(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { expandedIndex = if (isExpanded) -1 else idx },
                            color = if (isExpanded) accent.copy(alpha = 0.10f) else tokens.elevatedSurface,
                            shape = RoundedCornerShape(14.dp),
                            border = BorderStroke(
                                width = 1.dp,
                                color = if (isExpanded) accent.copy(alpha = 0.7f) else tokens.borderSubtle
                            )
                        ) {
                            Column(modifier = Modifier.padding(11.dp)) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                                ) {
                                    Surface(
                                        color = accent.copy(alpha = 0.18f),
                                        shape = RoundedCornerShape(6.dp)
                                    ) {
                                        Text(
                                            text = topic.badge,
                                            style = MaterialTheme.typography.labelSmall,
                                            color = accent,
                                            fontWeight = FontWeight.Bold,
                                            modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp)
                                        )
                                    }
                                    Text(
                                        text = topic.title,
                                        style = MaterialTheme.typography.titleSmall,
                                        color = tokens.textPrimary,
                                        fontWeight = FontWeight.SemiBold,
                                        modifier = Modifier.weight(1f)
                                    )
                                }
                                Spacer(modifier = Modifier.height(4.dp))
                                Text(
                                    text = topic.summary,
                                    style = MaterialTheme.typography.labelSmall,
                                    color = tokens.textSecondary
                                )
                                if (isExpanded) {
                                    Spacer(modifier = Modifier.height(6.dp))
                                    Text(
                                        text = "Tip: ${topic.tip}",
                                        style = MaterialTheme.typography.labelSmall,
                                        color = accent,
                                        fontWeight = FontWeight.Medium
                                    )
                                }
                            }
                        }
                    }
                }

                Spacer(modifier = Modifier.height(12.dp))

                Button(
                    onClick = onGotIt,
                    modifier = Modifier.fillMaxWidth(),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = tokens.accentPrimary,
                        contentColor = if (tokens.isLight) Color.White else Color.Black
                    ),
                    shape = RoundedCornerShape(12.dp)
                ) {
                    Icon(
                        imageVector = AppIcons.Check,
                        contentDescription = null,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(Modifier.width(6.dp))
                    Text("Got It", fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}
