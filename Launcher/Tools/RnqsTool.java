// Uses the Universal Pokemon Randomizer ZX (GPL-3.0), so this file is GPL-3.0 as well (see Launcher/Licenses).
import com.dabomstew.pkrandom.Settings;
import java.io.*;

// Usage:
//   java -cp PokeRandoZX.jar;Tools RnqsTool info   <in.rnqs>
//   java -cp PokeRandoZX.jar;Tools RnqsTool levels <in.rnqs> <out.rnqs> <percent>   copy with a new trainer level boost
//   java -cp PokeRandoZX.jar;Tools RnqsTool blank  <out.rnqs> <romName>             all-default (nothing randomized)
//   java -cp PokeRandoZX.jar;Tools RnqsTool show   <in.rnqs>                        the rules below, one key=value per line
//   java -cp PokeRandoZX.jar;Tools RnqsTool edit   <in.rnqs> <out.rnqs> <key=value>...
public class RnqsTool {
    // key -> enum field in Settings
    static final String[][] ENUMS = { {"starters", "startersMod"}, {"wild", "wildPokemonMod"}, {"trainers", "trainersMod"}, {"abilities", "abilitiesMod"},
        {"stats", "baseStatisticsMod"}, {"movesets", "movesetsMod"}, {"evolutions", "evolutionsMod"} };
    static java.lang.reflect.Field field(String name) throws Exception { java.lang.reflect.Field f = Settings.class.getDeclaredField(name); f.setAccessible(true); return f; }
    static void show(Settings s) throws Exception {
        System.out.println("trainerLevels=" + (s.isTrainersLevelModified() ? s.getTrainersLevelModifier() : 0));
        System.out.println("wildLevels=" + (s.isWildLevelsModified() ? s.getWildLevelModifier() : 0));
        for (String[] e : ENUMS) System.out.println(e[0] + "=" + field(e[1]).get(s));
    }
    @SuppressWarnings({"unchecked", "rawtypes"})
    static void set(Settings s, String key, String value) throws Exception {
        if (key.equals("trainerLevels")) { int n = Integer.parseInt(value); s.setTrainersLevelModified(n != 0); s.setTrainersLevelModifier(n); return; }
        if (key.equals("wildLevels")) { int n = Integer.parseInt(value); s.setWildLevelsModified(n != 0); s.setWildLevelModifier(n); return; }
        for (String[] e : ENUMS) if (e[0].equals(key)) { java.lang.reflect.Field f = field(e[1]); f.set(s, Enum.valueOf((Class) f.getType(), value)); return; }
        throw new IllegalArgumentException("Unknown rule: " + key);
    }
    static Settings load(String p) throws Exception { try (FileInputStream in = new FileInputStream(p)) { return Settings.read(in); } }
    static void save(Settings s, String p) throws Exception { try (FileOutputStream out = new FileOutputStream(p)) { s.write(out); } }
    static void info(Settings s) {
        System.out.println("rom=" + s.getRomName() + " trainerLevelModified=" + s.isTrainersLevelModified()
            + " trainerLevel%=" + s.getTrainersLevelModifier() + " wildLevel%=" + s.getWildLevelModifier()
            + " startersMod=" + s.getStartersMod() + " wildMod=" + s.getWildPokemonMod() + " trainersMod=" + s.getTrainersMod());
    }
    public static void main(String[] a) throws Exception {
        switch (a[0]) {
            case "info": info(load(a[1])); break;
            case "show": show(load(a[1])); break;
            case "edit": {
                Settings s = load(a[1]);
                for (int i = 3; i < a.length; i++) { String[] kv = a[i].split("=", 2); set(s, kv[0], kv[1]); }
                save(s, a[2]); show(load(a[2])); break;
            }
            case "levels": {
                Settings s = load(a[1]);
                s.setTrainersLevelModified(true);
                s.setTrainersLevelModifier(Integer.parseInt(a[3]));
                save(s, a[2]); info(load(a[2])); break;
            }
            case "blank": {
                Settings s = new Settings();
                s.setRomName(a[2]);
                for (java.lang.reflect.Field f : Settings.class.getDeclaredFields()) {
                    if (java.lang.reflect.Modifier.isStatic(f.getModifiers())) continue;
                    f.setAccessible(true);
                    if (f.get(s) != null) continue;
                    Class<?> t = f.getType();
                    if (t.isEnum()) { f.set(s, t.getEnumConstants()[0]); System.out.println("  " + f.getName() + " -> " + t.getEnumConstants()[0]); }
                    else if (t == String.class) f.set(s, "");
                    else System.out.println("  still null: " + f.getName() + " (" + t.getSimpleName() + ")");
                }
                save(s, a[1]); info(load(a[1])); break;
            }
        }
    }
}
