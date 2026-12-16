package fr.trill.covoit.exception;

import fr.trill.covoit.dto.ErrorResponse;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

@RestControllerAdvice
public class TripExceptionHandler {

    @ExceptionHandler(TripCapacityExceededException.class)
    public ResponseEntity<ErrorResponse> handleCapacityExceeded(TripCapacityExceededException ex) {
        return ResponseEntity.status(HttpStatus.CONFLICT)
                .body(new ErrorResponse("TRIP_CAPACITY_EXCEEDED", ex.getMessage()));
    }

    @ExceptionHandler(InvalidTripLocationsException.class)
    public ResponseEntity<ErrorResponse> handleInvalidTripLocations(InvalidTripLocationsException ex) {
        return ResponseEntity.status(HttpStatus.BAD_REQUEST)
                .body(new ErrorResponse("VALIDATION_ERROR", ex.getMessage()));
    }

    @ExceptionHandler(TripNotFoundException.class)
    public ResponseEntity<ErrorResponse> handleTripNotFound(TripNotFoundException ex) {
        return ResponseEntity.status(HttpStatus.NOT_FOUND)
                .body(new ErrorResponse("TRIP_NOT_FOUND", ex.getMessage()));
    }

    @ExceptionHandler(NotDriverTripException.class)
    public ResponseEntity<ErrorResponse> handleNotDriverTrip(NotDriverTripException ex) {
        return ResponseEntity.status(HttpStatus.FORBIDDEN)
                .body(new ErrorResponse("FORBIDDEN", ex.getMessage()));
    }

    @ExceptionHandler(TripNotModifiableException.class)
    public ResponseEntity<ErrorResponse> handleTripNotModifiable(TripNotModifiableException ex) {
        return ResponseEntity.status(HttpStatus.CONFLICT)
                .body(new ErrorResponse("TRIP_NOT_MODIFIABLE", ex.getMessage()));
    }

    @ExceptionHandler(TripHasConfirmedBookingsException.class)
    public ResponseEntity<ErrorResponse> handleTripHasConfirmedBookings(TripHasConfirmedBookingsException ex) {
        return ResponseEntity.status(HttpStatus.CONFLICT)
                .body(new ErrorResponse("TRIP_HAS_CONFIRMED_BOOKINGS ", ex.getMessage()));
    }
}
