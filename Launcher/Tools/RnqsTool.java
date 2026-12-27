import com.dabomstew.pkrandom.Settings;
import java.io.*;

// Usage:
//   java -cp PokeRandoZX.jar;Tools RnqsTool info   <in.rnqs>
//   java -cp PokeRandoZX.jar;Tools RnqsTool levels <in.rnqs> <out.rnqs> <percent>   copy with a new trainer level boost
//   java -cp PokeRandoZX.jar;Tools RnqsTool blank  <out.rnqs> <romName>             all-default (nothing randomized)
public class RnqsTool {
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
