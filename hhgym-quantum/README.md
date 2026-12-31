# hhgym-quantum

**Quantenphysik vom Photoeffekt bis zur Verschränkung, mit Potentialen, Versuchen und Rechenwegen.**

hhgym-quantum zeichnet Bilder zur Quantenphysik. Man nennt ein Quantenobjekt mit
einer Angabe, etwa ein Elektron mit 54 V, oder ein Potential, und das Paket
rechnet Wellenlänge, Impuls, Energien und Wellenfunktionen aus.

Bibliotheken ergänzen Versuche mit Photonen und Materiewellen, Wellenpakete,
Tunneleffekt, Spin, Qubits, Verschränkung, Quantenstatistik, Energiebänder,
Arbeitsblätter und Filme.

## Dokumentation

- Deutsch: [hhgym-quantum-doc-de.pdf](hhgym-quantum-doc-de.pdf)
- English: [hhgym-quantum-doc-en.pdf](hhgym-quantum-doc-en.pdf)

## Laden

```latex
\usepackage[matter]{hhgym-quantum}   % oder [all]

\quantDraw{well, width=1}
\quantSteps{electron, voltage=54 V}{}
\quantDoubleSlit[hits=1500]{electron, voltage=50 kV}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`.

## Befehle

| Befehl | Inhalt |
|---|---|
| `\quantDraw` | Potential mit Energien und Wellenfunktionen |
| `\quantValue`, `\quantRawValue`, `\quantStore` | einzelne Werte |
| `\quantSteps` | Rechenwege |
| `\quantDefine`, `\quantset`, `\quantGap` | eigene Namen, Voreinstellungen, Lücken |

## Bibliotheken

Laden mit `\usepackage[photons,matter]{hhgym-quantum}` oder `\hhgymuselibrary{quantum}{photons,matter}`; `all` lädt alle.

| Bibliothek | Befehle | Inhalt |
|---|---|---|
| `photons` | `\quantPhotoeffect`, `\quantPhotocell`, `\quantLED`, `\quantCompton` | Photoeffekt, Leuchtdioden, Compton-Effekt |
| `matter` | `\quantDiffractionTube`, `\quantBragg`, `\quantDavissonGermer`, `\quantDoubleSlit` | Elektronenbeugung, Doppelspalt mit einzelnen Treffern |
| `interferometer` | `\quantBeamSplitter`, `\quantInterferometer` | einzelne Photonen, Weginformation, Quantenradierer |
| `packets` | `\quantPacket`, `\quantUncertainty`, `\quantEvolution` | Wellenpakete, Unbestimmtheit, zeitliche Entwicklung |
| `tunnelling` | `\quantBarrier`, `\quantTransmission`, `\quantSTM`, `\quantAlphaDecay` | Tunneleffekt, Rastertunnelmikroskop, Alphazerfall |
| `spin` | `\quantSternGerlach`, `\quantSpin`, `\quantZeeman`, `\quantRabi` | Spin im Magnetfeld |
| `qubits` | `\quantBloch`, `\quantMeasure`, `\quantKey`, `\quantCircuit` | Bloch-Kugel, Messung, BB84, Schaltungen |
| `entanglement` | `\quantBell`, `\quantCorrelation`, `\quantTeleport` | Bell-Zustände, CHSH-Test, Teleportation |
| `precision` | `\quantFineStructure`, `\quantLambShift`, `\quantTwoPhoton` | Feinstruktur, Lamb-Verschiebung |
| `statistics` | `\quantOccupation`, `\quantDistribution`, `\quantCondensate`, `\quantHongOuMandel` | Fermi- und Bose-Verteilung, Kondensation |
| `bands` | `\quantBands` | Energiebänder aus vielen Potentialtöpfen |
| `worksheet` | `\quantTask`, `\quantSolution`, `\quantSheet`, `\quantBlank` | Aufgaben mit Zufallszahlen und Lösungen |
| `animation` | `\quantStages`, `\quantPlay`, `\quantSlides`, `\quantFilm`, `\quantFrames`, `\quantAnimate` | Schritte, Folien und Filme |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-atom](../hhgym-atom/) | Atome, Elemente, Energieniveaus und Photonen, wird selbst geladen |
| [hhgym-base](../hhgym-base/), [hhgym-cas](../hhgym-cas/), [hhgym-lux](../hhgym-lux/) | Basis und Rechenmodule der Sammlung, werden selbst geladen |
| TikZ | zeichnet alles |
| amsmath, amssymb | Formeln |
| animate | nur für Filme |

## Herkunft und Lizenz

Neuentwicklung ohne fremden Code. Die Quellen der Daten nennt die Dokumentation.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
