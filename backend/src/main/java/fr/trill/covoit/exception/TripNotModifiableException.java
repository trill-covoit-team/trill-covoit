package fr.trill.covoit.exception;

public class TripNotModifiableException extends RuntimeException {
    public TripNotModifiableException() {
        super("Ce trajet a été annulé, terminé ou a déja commencé");
    }
}
